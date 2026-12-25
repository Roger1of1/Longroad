# Clear first minute: one buildable specification

Date: 24 December 2026 (Seattle). Integration branch: `claude/clear-first-minute`, cut from `claude/sleepy-meitner-fcf9up` at `e3243a37`.
Launch videos start about 15 January 2027. Nothing new after 8 January, only fixes.

**Where this comes from.** Roger, 24 December 2026: people open the app and do not understand it ("那些操作系统莫名其妙的，然后解释也有点沉浸在自己的世界里"); the
widget "就走一下然后就不动了"; some things are needlessly hidden behind a tap; body age "显示的太保守了", without a likely range; solve these with experts from every
field before the next character animation. Three first-time users looked at the screens
([research/2026-12-24-first-time-user-test.md](../research/2026-12-24-first-time-user-test.md)), eight fields proposed, four reviewers argued, and one
design lead wrote this. The lead session read it against the evidence and accepted it with the amendments marked "Lead".

This document decides. Where the panel disagreed, the choice is made here and the reason is given in one line.
Choices only Roger can make are in section 9, each with a recommendation. They do not stop the build: everything stays on `claude/...` branches until he
has seen the pictures and said yes. Every file named was opened or listed in the repository.
File paths are relative to the repository root. "New" marks a file that does not exist yet.

Assumed launch build: the **Beta** configuration (scene Home, drawn figure, moving widget). The public Release build keeps its classic
Home; it only inherits the changed words and the open body age.

---

## 1. The idea, and the test it has to pass

### 1.1 The idea

Longroad is one picture of how your body is doing today. Today the picture is mute: nothing says that the hill, the sky and the person
mean anything, and touching them gives no answer. So we give the picture three plain labels that live in the white card at the foot
(Energy, Recovery, You today), and we let the big sentence at the top answer whatever you touch. The first screen after install is that
same picture on a sample day, with three choices (Rested, Usual, Worn out) that change the hill, the sky and the person at once, so the
picture teaches itself. Someone who skips stays on that living sample. The widget always carries one sentence and answers a tap with the
reason. Body age opens at once with one number from a formula that no longer discounts everything twice.

### 1.2 The ten-second test

Show the phone to someone who has never seen the app. Ten seconds. Take the phone away. Ask three questions.

| Question | Pass |
|---|---|
| What is this about? | "How my body is doing today", from my watch, in any words |
| How is this person's energy, or recovery, today? | The right one, from the screen they saw |
| Where would you tap, and what would happen? | Points at a cell, the sky, the hill or the person, and says "it tells me why" or "it changes" |

Run it on four screens, one screen per person: the first screen, Home on an ordinary day, Home on a rainy uphill day, the small widget
on a Home Screen (for the widget the second question may be answered from its one sentence).
Pass: four of five people per screen, in English. If a screen fails, change words, not layout.
First run on rendered pictures by 30 December. Second run on the phone on 5 or 6 January.

### 1.3 Rules every lane keeps

1. No words over the figure, on Home or on the widget, at any text size.
2. A picture word (hill, road, sky, rain, clouds) appears only next to its meaning, in the same sentence.
3. The answer comes first. The method comes last, folded.
4. One reading has one name and one set of states everywhere: Home, Details, pages, widget, VoiceOver values.
5. A sample is stamped "Sample day" on every page and never reaches the store or the widget.
6. Nothing in the app needs a tap to be revealed.
7. No breathing, no bounce, no cut between poses. New animation goes in only after Roger has watched it.

---

## 2. Names

### 2.1 The table

| What | English | Chinese | States (English) | States (Chinese) | Time it covers |
|---|---|---|---|---|---|
| The hill | Recovery | 恢复 | Good, Normal, Low, Very low | 很好、正常、偏低、很低 | last 7 nights |
| The sky | Energy | 精力 | High, Medium, Low | 充足、一般、偏低 | now, estimated |
| The person | You today | 今天的你 | Like a kid, Your usual self, Looking old | 像个小孩、和平常一样、有点显老 | last night |
| Place on the road | Steps | 步数 | a count | 一个数 | so far today |
| Weekly number | Body age | 身体年龄 | one number | 一个数 | past months, weekly |
| Pull-up sheet | Details | 详细数据 | | | |
| Comparison word | your usual | 你的平常 | | | |
| Demo data | Sample day | 示例 | | | |

Why these: three of four reviewers chose "Recovery"; "a bit strained" was read as a pulled muscle. "Energy" and "Steps" need no lesson.

### 2.2 The rule about age

"Age", "years", "younger" and "older" belong to **Body age only**. The daily figure is never an age. It is named by how he looks:
"You slept less, so you look old today". All three testers mixed the two up, and on many days the two would point in opposite directions.
"Old man" and "old-timer" are not used: women use the app, and the first is unkind, the second was a riddle.

### 2.3 Where picture words stay

- In the first screen's sentences and in the answer to a tap, always with the meaning ("Rain: low energy until about 5:00 PM").
- In the widget's facts, same form.
- In VoiceOver's description of the picture (`Sources/SceneRendering/SceneVocabulary.swift`). Only its figure-age words change.

### 2.4 Words that leave the screens a new user meets

Notebook, 笔记本. Resistance, 阻力. Go, Steady, Care, Recover as words for a slope (稳着来, 悠着点, 放开走, 歇一歇). A bit strained, Strained,
Fully recovered. Plenty of energy. Clear, Cloudy, Rain without "energy" beside them. Day so far. "% of today's road". Sketch, 线稿, 草稿.
Hillside, 山坡, in sentences (the widget's name stays). Calibrating, 校准. Baseline, 基线, 常态. "What comes when". "An honest not yet".
C, G, O and 小, 大, 老 under the heads. Child's day, Grown-up's day, Old-timer's day. On par with your peers, 与同龄人持平. Likely range,
可能的区间. Hidden for privacy. Check-in, 打卡, as a title. Read till the page is full.

Out of scope until after 15 January: Settings pages other than the rows named here, the paywall, the locked Home, notifications, Methods
text that is not about body age, and the Live Activity beyond its two reading lines.

One exception, made on 25 December: the page behind "How it works" that explains the method opens with two sections about the picture and names its
chapters after the readings. Somebody who has just learnt "the hill is your recovery" on Home must not read there that the slope is "how much resistance your
body has", so those two sections, the chapter names (Recovery, Energy, Steps) and the lines that still used a retired name have Home's words.

---

## 3. The screens

**Sections 3.10 (after the second test) and 3.11 (Roger, the same night) win wherever they differ from 3.1 to 3.9.**

Notation: sizes are points at the default text size. "Headline" is Home's largest line (`homeVerdict`, Alegreya Sans Medium 30,
`Shared/Notebook/NotebookFont.swift`). Every new string is given as English / Chinese. `%@` is a time or a count.

### 3.0 One time rule

Energy end times are estimates, so they are shown to the quarter hour with "about". New pure function in
`Sources/VitalsCore/ApproximateClock.swift` (new): `quarterHour(_ date: Date, after now: Date, calendar: Calendar) -> Date`.
The quarter hour the time falls on, or the next one: 2:39 PM becomes 2:45 PM, 2:50 PM becomes 3 PM (until later on 25 December the nearest; see 3.14 f).
If that is not later than now, the next quarter after now.
Used by Home, Details and the Energy page's sentences. Chart axes and the value under a finger on a chart keep the exact minute.

### 3.1 First launch and skip

**Decision.** There is no tutorial. First launch opens the real full-screen Home on a sample day. (Merges O1, O2, V2, V3, I4, K1.
Rejected: a separate lesson page and a legend page, which are things to read; dragging the hill or the sun, which nobody can discover
and which fights the swipe up; an automatic introduction, because Roger does not want unasked movement.)

New screen `App/Example/SampleHomeScreen.swift` (new), used in three places: as the first step of onboarding, as Home until the person's
own first picture, and from Settings.

**What is on screen, top to bottom (mode "choosing")**

| Place | Content |
|---|---|
| Header, where the date stands | "Sample day" / 示例 |
| Header, right | only the Settings button, and only after onboarding; nothing on first launch |
| Headline, before any tap | "One picture of how your body is doing" / 一幅画，看懂今天的身体 |
| Under it, `.lead` text | "Drawn from your Apple Watch every morning. Try one:" / 每天早上用 Apple Watch 的数据画成。选一个看看： |
| Picture | sample "Rested": downhill, sun, the child walking |
| Foot card, row 1 | three choices: "Rested" 歇够了, "Usual" 和平常一样, "Worn out" 累着了; "Rested" carries the wash |
| Foot card, row 2 | primary "Use my data" 用我的数据; quiet "Look around first" 先随便看看 |

The foot card has the same shape and height as the real Home's (3.3): one row of three cells over one row of two buttons. So what a
person learns here is where they will find it later.

**A tap on a choice.** Within 0.35 s the picture dissolves to the other day (same screen, no push), a light selection tick is felt,
the chosen cell gets the wash, and the text becomes:

| Choice | Headline | Line under it |
|---|---|---|
| Rested | "Good recovery, easy hill. High energy, clear sky" / 恢复得好，路就好走；精力足，天就晴 | "The person is you: like a kid today" / 小人就是你：今天像个小孩 |
| Usual | "Normal recovery, flat road. Medium energy, clouds" / 恢复正常，路就平；精力一般，云就多 | "The person is you: your usual self" / 小人就是你：和平常一样 |
| Worn out | "Low recovery, steep hill. Low energy, rain" / 恢复不够，坡就陡；精力不足，就下雨 | "The person is you: looking old today" / 小人就是你：今天有点显老 |

The three choices show all three skies, three of the slopes and all three figures, one to one. That is the whole legend, learned by
playing. The choices describe a state, never "a short night": the hill follows about a week of nights against the weeks before
(`detail.slope.how`), so "one bad night makes a steep hill" would be false. The Recovery page says so.

**"Use my data"** opens the Apple Health page (3.1.1). **"Look around first"** ends onboarding and leaves the same screen up in mode
"looking" (3.2). No other exit, no "Skip" word: one quiet button that says what happens.

Reduce Motion: a plain 0.2 s fade. The figure still walks as it does on Home under that setting today.

VoiceOver: headline, line, picture description, then the three choices (each a button, the chosen one with the selected trait), then
the two buttons. Accessibility text sizes: the choices stack in one column (`RowOrColumnLayout`), the text scrolls above the figure as on
Home (`SceneTextColumn`). Dark appearance: the painting is lit by the sample's own hour (10:30, day light); the foot card follows the
appearance, as Home does today.

**3.1.1 The Apple Health page** (`App/Onboarding/OnboardingHealthStep.swift`, one page, reached only from "Use my data")

| Part | English | Chinese |
|---|---|---|
| Title | Now draw yours | 现在来画你的 |
| Lead | Longroad reads your sleep, heart and steps from Apple Health. Everything stays on this iPhone. | Longroad 从「健康」读取你的睡眠、心跳和步数。数据只留在这台 iPhone 上。 |
| Folded row | Everything it reads | 具体读哪些 |
| Fine print | the existing sentence `MethodsContent.disclaimer` (`App/Notebook/WellnessDisclaimer.swift`) | the same |
| Button | Continue | 继续 |

The back arrow returns to the sample. There is no "Allow access" and no "Not now" on this page: Apple's guidance asks for one button
before its own sheet, and the way out is one step back. "About you" and the region picker leave this page; Settings has them.
After Apple's sheet, onboarding ends and Home shows the sample with a status line (3.2) until the first own picture.
The wellness line stands here, on the page everyone with real numbers passes, not on the first screen.

**What leaves the first path:** night data, notifications, "The first weeks are a sketch", page names, page numbers, tally marks. In the
Internal build WHOOP is connected in Settings. (Beta has no WHOOP: `App/BuildVariant.swift`.) The duplicate-steps page stays, only where
WHOOP writes steps.

**No means no.** Today `completeOnboarding()` calls `appBecameActive()`, which always calls `requestHealthAuthorizationOnce()`
(`App/AppEnvironment.swift`), and a missing notification choice makes start-up ask for notifications. So:

- `AppPreferences` gains `healthChoice: HealthChoice?` (`requested`, `deferred`; nil is today's behaviour for people who already use the
  app; encoded only when set).
- "Look around first" writes `healthChoice = .deferred` and `notificationChoice = .deferred`.
- While `healthChoice == .deferred`, `appBecameActive()` skips `requestHealthAuthorizationOnce()`, `ensureHealthReady()`,
  `requestProfileAdditionsOnce()` and `startBackfill()`.
- "Use my data", from any place, goes through one new function `AppEnvironment.startUsingHealth()`: write `.requested`, request, then the
  first-day order of `completeOnboarding()` (replay first, then `appBecameActive()`). `requestHealthAccess()` cannot be reused alone,
  because after onboarding it stops before the history is read.
- Notifications are asked once, inside the first focus session (3.7).

### 3.2 The sample day as Home

Shown whenever the scene Home is chosen, there is no settled picture (`SceneScreenModel.hasSettledSnapshot` is false) and no focus
session is running. It replaces the blank grid page.

**Mode "looking"** (after "Look around first", and always after "Use my data"):

| Place | Content |
|---|---|
| Header | "Sample day" / 示例; the Details button; Settings |
| Headline | the sample's day sentence, as on a real day ("Take a 25-min walk") |
| Status line under it | see the table below; none while nothing has been asked |
| Picture | the last chosen sample; tapping its parts answers as on Home (3.4) |
| Foot card, row 1 | the three-cell key row with the sample's readings (3.3) |
| Foot card, row 2 | left: "Use my data" 用我的数据 until Health was asked, then "Start focus" 开始专注 (the real one). Right: "Change the day" 换一天看看, which brings the three choices back |

**Status line.** It comes from the real model's chrome (`SceneChrome.resolve`) and `FirstPictureOutlook`, one pure mapping
`SampleStatus` (new, `Sources/AppPresentation/Example/SampleStatus.swift`):

| Case | English | Chinese |
|---|---|---|
| Health not asked | (no line) | |
| reading history | "Drawing your own day now", with the thin progress rule | 正在画你自己的这一天 |
| last night is on record | "Your own day comes today" | 你自己的那张，今天就到 |
| nights, but not last night | "Wear your watch tonight. Your own day comes tomorrow" | 今晚戴着表睡，明早就有你自己的 |
| no nights at all | "No nights found yet" + link "What do I need?" | 还没找到夜里的记录 + 需要准备什么？ |
| birthday or sex missing | "Add your birthday and sex in Health" (opens Settings, as today) | 去健康 app 填一下生日和性别 |

This ends the endless "tomorrow" that people without a watch read today.

**"What do I need?"** is `FirstRunDetailPage.swift` cut down to one card and one button:
"An Apple Watch worn to sleep draws your hill, your sky and you." / 戴着 Apple Watch 睡觉，才能画出你的山坡、天空和小人。
"Allow both sleep and heart rate in Health. With only one, no night counts." / 在健康 app 里，睡眠和心率都要允许读取。只允许一个，哪一晚都不算。
"With only an iPhone, Longroad can count your steps, but it cannot draw your day." / 只有 iPhone 的话，能数步数，但画不出你的一天。
"It takes a few weeks to learn your usual. Until then the hill is a dashed line." / 要几周才知道你平常什么样。在那之前，山坡先画成虚线。
Button: "Check Health access" / 查看健康权限 (the Settings Health page).

**Details from the sample** opens the same sheet over the sample's models; its header stamp and every page's stamp read "Sample day".

**The first own picture.** When `hasSettledSnapshot` turns true, the sample page fades to the real Home in 0.6 s, "Sample day" gives way
to the date, and nothing else is announced. If a sheet is open, the change waits until it closes. The figure's own unlearned slope is the
dashed line it is today, and touching it says why (3.4).

**The three sample days** (`Sources/AppPresentation/Example/ExampleDay.swift`, `ExampleHome.swift`). All stand at 10:30, so the light is the
same and any two recordings match.

| | Rested | Usual | Worn out |
|---|---|---|---|
| Recovery (tier) | Good (go), HRV above the usual band for the last 4 nights | Normal (steady) | Very low (recover), as `steepRain` today |
| Sky now, then | clear, medium from about 2:45 PM | cloudy, high from about 11:30 AM, low from 8:30 PM | rain, medium from about 12:15 PM |
| Figure, reason | child, slept longer | middle, usual | old, slept less |
| Last 7 heads (last = today) | middle, middle, old, middle, middle, child, child | middle, child, middle, old, middle, middle, middle | middle, middle, child, middle, middle, old, old |
| Asleep last night (usual 7 h 36) | 8 h 20 | 7 h 30 | 5 h 50 |
| Steps so far, by bedtime | 6,240, about 9,100 | 5,100, about 8,300 | 2,300, about 5,000 |
| Day sentence | "Take a 25-min walk" | "Take a 25-min walk" | "Take it easy today" |
| Body age | the same number on all three (it moves over months) | | |

The body-age number is computed by the formula from the sample person's inputs (section 4.7), never typed in.
One test per day checks that hill, sky, figure, sentence, sleep, steps and today's head tell one story.

**No data at all, first days, ordinary day** are therefore: sample; sample with a status line; real Home.

### 3.3 Home on an ordinary day

**Decision.** One row of three cells joins the foot card, and the headline answers. (I1, I2, I5, O5. Rejected: W2's line of links under
the headline, which does not point at the picture and stays as the fallback; K2's words in the ground, where Roger removed the notes on
1 December and where the feet and the grabber are; a raised card, which would cover the picture; body age on Home, two ages side by side.)

```
 sunday, january 3                         [Details] [Settings]
 Take a 25-min walk                         <- headline, 1 to 2 lines
                       (sky)
             (figure on the hill)
                    -----                    <- grabber only, no caption
 +-----------------------------------------------------------+
 | (sun) Energy     | (slope) Recovery  | (person) You today |   52 pt row
 |       High       |         Normal    |          Slept less|
 |-----------------------------------------------------------|
 | [ Start focus ]                       How do you feel?     |   64 pt, unchanged
 +-----------------------------------------------------------+
```

**The key row** (`App/Home/Scene/SceneKeyRow.swift`, new).

- Place: inside the existing card (`HomeActionStrip` in `App/Home/HomePage.swift` gains an optional `top` slot, empty by default, so the
  classic Home and the paywall are unchanged). A printed rule separates it from the buttons.
- Height 52: a 44 pt tap target, 4 above, 4 below. Three equal columns, 4 pt apart.
- Cell: the mark at 20 pt (`NotebookMark.weather(_:)`, the tier's slope mark in `App/Notebook/NotebookMark+Tier.swift`, `.person`), 6 pt,
  then two lines: the name at 12.5 regular, second ink; the value at 15 medium, first ink. One line each, never wrapped,
  `minimumScaleFactor(0.8)`.
- Measured: the longest English value, "Moved more", is 73.6 pt at 15 pt; the longest Chinese value has four characters, 60 pt. A cell has
  about 106 pt on a 375 pt screen and 88 pt on a 320 pt one, so 73.6 + 26 fits at full size on the first and at 0.8 on the second.
- The picture does not move: `SceneLayoutMetrics.FullScreen.footReach` stays 78. The room between the ground's low end and the card goes
  from 112 to 60 pt on 375 x 667, 390 x 844 and 402 x 874, and from 133 to 81 on 440 x 956. The grabber needs 29
  (`SceneNotebookHandle.gripBand`). Where a foot reaches under the line and less is left, the grabber goes by its own rule; the header
  button and the swipe stay.
- The caption "Swipe up for the Notebook" is removed: with the row in place the picture carries less text than today.

**Cell values**

| Cell | Source | English | Chinese |
|---|---|---|---|
| Energy | the sky now (`WeatherReadout.current`) | High, Medium, Low | 充足、一般、偏低 |
| Recovery | `SlopeReadout.tier` | Good, Normal, Low, Very low | 很好、正常、偏低、很低 |
| You today | `FigureAgeReadout.shownReason` and level | see below | |

| Reason | English | Chinese |
|---|---|---|
| child: sleep length, night heart, movement, other | Slept more, Good night, Moved more, Like a kid | 睡得多、歇得好、动得多、像个小孩 |
| middle: usual, travel | As usual, Traveling | 一切如常、在路上 |
| old: sleep length, night heart, late bedtime, movement | Slept less, Rough night, Late night, Moved less | 睡得少、没歇好、睡得晚、动得少 |
| old: strain, unwell, other | Hard week, Unwell, Looking old | 这几天累、身体不适、有点显老 |
| any cell waiting for last night | Waiting | 等数据 |

The cell gives the cause, because the picture already shows the look. A cell never shows yesterday's reading.
With body age turned off by an older setting, `HomeLayout` drops the figure's entry; the row then shows two cells.

**Energy says the sky.** The word follows the sky the person sees. If the person answered "How do you feel?" within its life and the
answer differs, the answer sentence adds it (3.4). It never contradicts the picture silently.

**The day's sentence** (`Sources/ActionEngine/ActionConstants+Copy.swift`; library tag unchanged, budgets 22 / 12 kept)

| Action | English | Chinese |
|---|---|---|
| walk, 1 | Walk {N} min today | 今天走 {N} 分钟 |
| walk, 2 (was "A {N}-min walk will do") | Take a {N}-min walk | 出门走 {N} 分钟 |
| easy day, 1 | Take it easy today | 今天轻松点 |
| easy day, 2 | Keep it light today | 今天别太累 |

**During a focus session** the row is hidden and the session card stands over the buttons, as today. **While the entitlement is pending**
nothing at the foot shows, as today. **Locked** Home is unchanged.

**The walking rule.** By day, with enough energy and no reason to sit, he walks on Home too, by the same function as the widget (3.8.3).
Otherwise the first shot of the video would show him walking on the widget and sitting in the app.

### 3.4 The answer to a tap

**What can be touched:** the three cells; the sky's piece (`SceneGeometry.skyRect`); the figure (`figureRect`); and, new, the hill: the area
under the ground line down to the card, less the grabber's target and the figure's zones. Hit order: figure, grabber, hill, sky. Each target
is at least 44 pt. The hill target must not swallow the upward drag that opens Details: it is a tap only, and it lets go once the finger
has moved the pull's start distance.

**What happens, in order**

1. On touch-up: a light selection tick, the cell gets a pale wash, and the headline changes to the answer with a 0.12 s fade. No paper fold
   (`changesAsPaper` takes 0.2 s and reads as slow). Words first, always.
2. The part responds in the picture and holds while the answer stands: the sky's piece grows to 1.06 over 0.18 s; the hill's pencil line is
   drawn 1.7 times as wide at full strength, in its own pencil colour, behind his feet; the figure does nothing in this version except on
   the cell. No overshoot, no blue line, no dip of the figure.
3. Under the answer: "See why ›" / 看看为什么 ›. It opens the page (Energy, Recovery, You today). A second tap on the same part opens it too.
4. A tap on another part answers that part. A tap on empty sky, or 8 seconds, brings the day's sentence back. No time limit while VoiceOver or
   Switch Control runs or at accessibility text sizes.

On the day's sentence itself a tap opens the page the advice comes from: Steps for a walk, Recovery for an easy day, You today for a bedtime.

**The answers** (new pure type `SceneAnswer` in `Sources/AppPresentation/Scene/SceneAnswer.swift`, new; parts `ScenePart`: sky, hill, you).
Keys `scene.answer.*`. Checked with the app's font: every English line fits two lines in the 325 pt column of a 375 pt screen.

| Part, state | English | Chinese |
|---|---|---|
| sky, High, until | Clear sky: high energy until about %@ | 天晴：精力充足，大约到 %@ |
| sky, Medium, until | Clouds: medium energy until about %@ | 多云：精力一般，大约到 %@ |
| sky, Low, until | Rain: low energy until about %@ | 下雨：精力偏低，大约到 %@ |
| sky, High, rest of day | Clear sky: high energy for the rest of the day | 天晴：今天接下来精力都充足 |
| sky, Medium, rest | Clouds: medium energy for the rest of the day | 多云：今天接下来精力都一般 |
| sky, Low, rest | Rain: low energy for the rest of the day | 下雨：今天接下来精力都偏低 |
| sky, waiting | The sky fills in once last night's sleep is here | 等昨晚的睡眠到了，天空才画上 |
| hill, Good | Downhill: you have recovered well this week | 下坡：这几晚恢复得很好 |
| hill, Normal | Flat road: your recovery is normal | 平路：这几晚恢复正常 |
| hill, Low | Uphill: your recovery is low this week | 上坡：这几晚恢复偏低 |
| hill, Very low | Steep hill: your recovery is very low | 陡坡：这几晚恢复很低 |
| hill, last night missing | The road is dashed until last night's sleep is here | 昨晚的睡眠还没到，路先画成虚线 |
| hill, learning | The road is dashed while Longroad learns your usual | 还在了解你的平常，路先画成虚线 |
| hill, other reason | No recovery reading today, so the road is dashed | 今天没有恢复读数，路先画成虚线 |
| you, child, slept longer | You slept longer, so you're like a kid today | 昨晚睡得多，今天的你像个小孩 |
| you, child, night heart | Your heart rested well, so you're like a kid today | 昨晚心脏歇得好，今天的你像个小孩 |
| you, child, moved more | You moved more yesterday, so you're like a kid today | 昨天动得多，今天的你像个小孩 |
| you, child, no single reason | You're like a kid today | 今天的你像个小孩 |
| you, middle | You're your usual self today | 今天的你和平常一样 |
| you, travelling | You're traveling, so today isn't compared | 你在路上，今天先不比较 |
| you, old, slept less | You slept less, so you look old today | 昨晚睡得少，今天的你有点显老 |
| you, old, night heart | Rough night for your heart, so you look old today | 昨晚心脏没歇好，今天的你有点显老 |
| you, old, late | You went to bed late, so you look old today | 昨晚睡得晚，今天的你有点显老 |
| you, old, moved less | You moved less yesterday, so you look old today | 昨天动得少，今天的你有点显老 |
| you, old, strain | A few hard nights, so you look old today | 这几晚没歇好，今天的你有点显老 |
| you, old, unwell | You're not feeling well. Rest today | 你说身体不适，今天多休息 |
| you, old, no single reason | You look old today | 今天的你有点显老 |
| you, waiting | You're drawn each morning, once last night is in | 每天早上，昨晚的数据到了才画 |

When the person's own answer is alive and its band differs from the sky's, the sky's answer gets a second, smaller line:
"You said %1$@ at %2$@" / 你在 %2$@ 说精力%1$@.

**VoiceOver order:** headline (and answer when one is chosen), the picture's description, then three buttons. Each button reads its name and its
full answer ("Recovery. Uphill: your recovery is low this week."), and a double tap opens the page. The picture's own taps stay hidden from
VoiceOver, so nothing is read twice.
**Accessibility text sizes:** the row shows three marks at 28 pt without words in one 44 pt line; the answer stands in the headline, which
scrolls above the figure where it must.
**Dark appearance:** the painting keeps the light of the hour; the card, the marks and the wash follow the appearance.
**Reduce Motion:** words and washes change; the sky's piece and the line change without animation.

**How the response is drawn.** One new environment value `sceneHighlight: ScenePart?` in SceneRendering, nil by default, read in
`Sources/SceneRendering/WatercolorBackdrop.swift`: a `scaleEffect` on `weatherPieces` about the lower corner of its paint that faces him (about its
centre the grown-up in mid-stride would have met it on the smallest phones), and the stroke width and opacity in `drawLines`. Nil draws every picture exactly as before, so widgets and image tests do not change.
The chosen part is `@State` in `HomeScenePage`, because the overlay sits in a timeline that restarts.

### 3.5 Body age, wherever it appears

**Decision.** Open at once, one number, one sentence. Label "Body age" / 身体年龄 in both languages; never "physical age" in English, which can be
read as calendar age.

**The page** (`App/Home/Detail/BodyAgeDetailPage.swift`), top to bottom:

1. "By our formula, your body age is" / 按我们的公式，你的身体年龄是 (`.lead`)
2. **33** and "yrs" / 岁. The largest thing on the page (`DetailFigure`, as today). "Early" / 初步 beside it while it is an early number.
3. "3 years younger than your real age, 36" / 比实际的 36 岁小 3 岁
4. The chart: 12 weeks, one line for body age, one dashed line for the real age. No band, no legend for a range.
5. "What makes it younger or older" / 什么让它变小或变大: one row per signal that counts, biggest effect first, with "Makes it younger" 让它变小 or
   "Makes it older" 让它变大. Walking speed is not listed under 50, where it does not count.
6. Folded "How it's figured" / 怎么算的. First line: "A wellness estimate. It doesn't say whether you have a health condition." /
   这是健康参考用的估计，不判断你有没有健康问题。 Then the existing method text and the data sources.

| Case | Line 3 |
|---|---|
| difference < 0 | "%1$lld years younger than your real age, %2$lld" ("1 year" in the singular) / 比实际的 %2$lld 岁小 %1$lld 岁 |
| difference > 0 | "%1$lld years older than your real age, %2$lld" / 比实际的 %2$lld 岁大 %1$lld 岁 |
| 0 | "The same as your real age" / 和实际年龄一样 |
| no birthday known | the number shown is the signed difference, line 1 reads "By our formula, your body age differs by" / 按我们的公式，你的身体年龄相差 |

The words come from the shown difference (`ReadoutText.bodyAgeTitle`), not from the engine's `BodyAgePresentation`, which stays as it is in
storage and exports. No praise for a one-year change: it is inside the noise.

**States without a number**

| State | English | Chinese |
|---|---|---|
| fewer than 7 scored nights | Wear your watch to sleep for a week, and your body age appears here. | 戴着手表睡一周，这里就会出现你的身体年龄。 |
| no cardio fitness reading in the last 90 days | Body age needs a recent cardio fitness reading. Your Apple Watch makes one from brisk outdoor walks, runs and hikes. | 身体年龄要用最近的心肺适能读数。戴着 Apple Watch 在户外快走、跑步或徒步，手表就会测。 |
| nothing read yet | Not yet | 还没有 |

Without a cardio fitness reading the number would sit within a year of the real age for 97% of people, which is exactly the complaint. So the
app says what is missing instead of showing the real age back. The sentence says where a reading comes from and tells nobody to walk: it also meets
people who use a wheelchair, for whom the watch makes none (25 December, lane B's question; until then "Take a few brisk outdoor walks with your watch"),
and "recent" is for someone whose last reading is more than 90 days old. "One walk" would be untrue: Apple says the first estimate takes a day of wear and
several outdoor workouts. The calibration checklist and its footnote are removed.

**The card in Details**: "Body age" in the group "Updated weekly" / 每周更新; value 33; line "3 years younger than your real age".
**The classic Home entry** (Release) and **the sample** show the same, open.
**The older widget's three-second line** (Release): `AgeLineText.estimate` becomes "Body age {delta} yrs" / 身体年龄 {delta} 岁, without the range.
The stored form in the settlement table is frozen and stays.
**Large text:** as the page does today. **VoiceOver:** the hero reads as one sentence, "By our formula, your body age is 33. 3 years younger than
your real age, 36."; the chart label is "Body age over the last %lld weeks, beside your real age" / 最近 %lld 周的身体年龄，和你的实际年龄对照.
**Lock Screen:** what iOS hides on a locked phone stays the person's own iOS setting.

### 3.6 Details, and the pages as far as they change

Sheet title and header button: "Details" / 详细数据. The paper, the cards and the drawings stay; only words, order of words and groups change.
(Rejected: "Your numbers"; three reviewers and the writer chose Details, and it is shorter in both languages.)

**Groups and cards** (`App/Notebook/Hub/NotebookHubToday.swift`). The group label is the time span, which is what makes readings that disagree
make sense.

| Group | Card | Headline | Second line | Value |
|---|---|---|---|---|
| Now 现在 | Energy | High energy 精力充足 | Until about 2:45 PM 大约到 2:45 | drawing: the strip, words High, Medium, Low |
| So far today 到现在 | Steps | 6,240 steps 6,240 步 | About 9,100 by bedtime 照这样走，睡前大约 9,100 步 | drawing: the line |
| Last night 昨晚 | You today | Looking old today 今天有点显老 | You slept less than usual. 昨晚比平常睡得少。 | drawing: seven heads |
| Last 7 nights 最近 7 晚 | Recovery | Normal 正常 | Inside your usual 在你的平常范围内 | drawing: the dot in the band; no "46 ms" |
| Updated weekly 每周更新 | Body age | 3 years younger than your real age | | 33 |

- "62% of today's road" goes everywhere, the classic Home included. It is a place on a curve that also counts sleep, not a share of a goal.
- When You today and Recovery point different ways, the Recovery card's second line becomes "Last night was rough. Your week is still normal." /
  昨晚没歇好，但这几晚还算正常。 (only for figure old with Recovery Good or Normal) or "Last night was good. Your week is still low." /
  昨晚歇得好，但这几晚还是偏低。 (figure child with Recovery Low or Very low).
- The week tab: "Steps" once, not twice; heads tappable as on the You today page.

**Contradictions the testers found, and their causes**

1. Two step totals on one page. The total counts the five-minute bucket that holds the waking moment; `StepsCurve.cumulative` drops it
   (`$0.start >= since`). Count every bucket that ends after `since`, so the curve ends on the total. Test: last point equals `stepsNow`.
2. "Today" in the seven heads was old while Home drew a child: the sample had no figure levels. The sample now sets them (3.2). A test holds, for
   every stored day, that the last head's level is the drawn level.

**Pages** (`App/Home/Detail/`)

- Energy: title "Energy". Words High, Medium, Low on the strip and in the rows ("Then medium energy" 之后精力一般). Caption "Until your energy
  dips" / 之后精力会下降; "Until it changes" / 之后会变; "Until it picks up" / 之后精力会回来. Advice sentences keep their meaning, with the
  quarter-hour time: "Do the demanding work before about 2:45 PM" / 费脑的事放在 2:45 左右之前.
- Recovery: gloss "How well you've recovered over the last 7 nights, from your heart while you sleep." / 最近 7 晚恢复得怎么样，看你睡着时的心跳。
  The four small slopes carry one word each: Good, Normal, Low, Very low. 46 ms stays here. Conclusions say recovery first: "46 is within your
  usual 41–55, so recovery is normal." / 46 在你平常的 41–55 之内，所以恢复正常。 (same pattern for the other `detail.slope.conclusion.*`).
  "How it's figured" keeps the sentence that it does not flip day to day.
- You today: titles "Like a kid today" 今天像个小孩, "Your usual self today" 今天和平常一样, "Looking old today" 今天有点显老. Gloss: "A better night than
  usual draws a kid. A rougher one draws an old person." / 比平常歇得好，就画成小孩；歇得差，就画成老人。 Under the heads stand weekday letters.
  A tap on a head shows that day's reason in one line under the strip ("Tuesday: you slept less" / 周二：睡得少). "Tomorrow morning starts
  fresh." / 明早重新开始。 (not after hard nights: one of them can show for a week, and that day says so). "An earlier night could change how you look
  tomorrow." / 今晚早点睡，明天的样子可能就变了。
  (Never "figure" in the app's English: beside numbers it reads as "number".)
- Steps: title "Steps". When the day's advice is a walk worked out from the person's own steps (`ActionParameterCalculator.walkMinutes`, not the
  cold-start 25), one sentence says why: "%lld minutes closes the gap between your usual day and %@ steps." /
  走 %lld 分钟，就补上你平常一天和 %@ 步之间的差。 On the cold-start value nothing is claimed.
- One card at the foot of the Today tab, once the first own picture is there and no Longroad widget is installed
  (`WidgetCenter.getCurrentConfigurations`): "Put this on your Home Screen" / 把它放到主屏幕上, opening three short steps. A close mark removes it for
  good. Priority 2: cut it first if this lane runs late.

### 3.7 Focus and "How do you feel?"

Focus gets small fixes only (Roger, 28 November). The button keeps its words and its place.

- Card: "Focusing · since 10:15 AM" / 专注中 · 10:15 开始. Line: "Focus until the page is full" / 专注到这一页写满. Under the shape: "Until about 10:55
  AM, then walk 10 min" / 大约到 10:55，然后走 10 分钟. The end is `panel.progress.interval.upperBound`.
- First time: "The page fills as time passes. When it's full, take a walk." / 时间到了，这一页就写满。写满就起来走走。 and once, a link
  "Remind me to stand up" / 到点提醒我起身, which asks for notifications (`NotificationPermissionPort`). Shown only while the choice is nil or
  deferred.
- On the first day, while a session runs, the sentence about tomorrow's data is not shown over it.
- After a walk: "Then back to it" / 然后接着专注.
- "How do you feel?": the sheet is headed by the question, not "Check-in" / 打卡. The feeling scale gets its own words: Bad, Not great, Okay, Good, Great /
  很差、不太好、还行、挺好、很好. The energy scale: Very low, Low, Medium, High, Very high / 很低、偏低、一般、充足、很足. One line under Save:
  "Your energy answers tune the forecast." / 精力的回答会用来校准预报。 The unwell note: "These nights won't count toward your usual, and body alerts pause.
  Turns off by itself after two weeks." / 这几晚不算进你的平常，身体提醒也会暂停。两周后自动关掉。
  Stored values and the ratings after a focus session do not change.

### 3.8 The widget (small and medium, drawn figure)

**3.8.1 At rest.** One line of text stands in the sky, always: the day's sentence, the same words as Home ("Take a 25-min walk"). A widget without a
word was "a sticker" to all three testers, and Home itself is a picture and one sentence.

- Place: the top band, 6% to 16.5% of the height (10 to 28 pt on a 170 pt widget, 9 to 24 on 148), 10 pt from the left and right edges; Medium 14 in the sky's ink (`SceneInk`'s table for the
  hour), no box, no veil. One line, set smaller only where it is too long (as built: 10 to 30 pt and 16 pt on the medium widget; most
  English lines are at full size, and none is ever cut, not even at the largest text size on the smallest widget).
- It never meets his head: on the small widget (170 pt) the highest head, the tallest body at the end of the steepest road, is at 32 pt (28 on a
  148 pt one).
- The sky's piece moves down and in so that it is whole and stays under the line. Today its rays leave the small widget (centre 29 pt from the top,
  64.6 pt wide). New places in `SceneLayoutMetrics`: small centre (0.79, 0.37), size 0.165; medium centre (0.88, 0.40), size 0.19 (both have moved since: 3.8.2's and 3.12's tables hold the last word, small (0.82, 0.375) and 0.135, medium (0.80, 0.33) and 0.165). Computed with the piece
  sizes in `WatercolorSky.swift`, sun, cloud and rain cloud are then whole on both sides of the picture (it changes sides once he passes the middle) and start at
  36 pt or lower on 170, 31 on 148. The painted
  widget uses the same table, so check its pictures and `tools/watercolor-art/scene_picture.py`, which copies it.
- Until the widget has been tapped three times, a second, smaller line reads "Tap for why" / 点一下看原因, only where the head leaves room for it.
- A placeholder shows its own line as today ("Open Longroad" / 打开 Longroad) and no facts. Never sample data.
- The dashes and the end dot ahead of his foot (`projectedPosition`) are not on the Home Screen widgets' picture: nobody could read them,
  and nothing beside them says what they are. The Steps page keeps them, because it explains them.

**3.8.2 A tap on him.** The line changes at once to a reason. Each tap gives the next: You today, Recovery, Energy, then the day's sentence again.
A reason stands 10 s, then the day's sentence returns. After 30 minutes or on a new day it starts from the first.
A tap anywhere else opens the app.

| Fact | English | Chinese |
|---|---|---|
| child: slept longer, night heart, moved more, other | Kid today: slept more · Kid today: good night · Kid today: moved more · Like a kid today | 今天像小孩：昨晚睡得多 · 今天像小孩：昨晚歇得好 · 今天像小孩：昨天动得多 · 今天像个小孩 |
| middle, travelling | Your usual self today · Traveling today | 今天和平常一样 · 今天在路上 |
| old: slept less, night heart, late | Old today: slept less · Old today: rough night · Old today: late night | 今天显老：昨晚睡得少 · 今天显老：昨晚没歇好 · 今天显老：昨晚睡得晚 |
| old: moved less, strain, unwell, other | Old today: moved less · Old today: hard week · Unwell: rest today · Looking old today | 今天显老：昨天动得少 · 今天显老：这几晚累 · 身体不适，多休息 · 今天有点显老 |
| Recovery | Downhill: good recovery · Flat: normal recovery · Uphill: low recovery · Steep: very low recovery | 下坡：恢复很好 · 平路：恢复正常 · 上坡：恢复偏低 · 陡坡：恢复很低 |
| Recovery, dashed | Dashed road: no reading | 虚线：今天没有读数 |
| Energy | Clear sky: high energy · Clouds: medium energy · Rain: low energy | 天晴：精力充足 · 多云：精力一般 · 下雨：精力偏低 |

All English lines measure at most 132.8 pt at 14 pt, inside the 150 pt line of a small widget.

*Build.* `NextFactIntent` (new, `Widget/Intents/`), a plain `AppIntent` in the widget process on the pattern of `ShowAgeLineIntent`. The control is
`Toggle(isOn: false, intent:)` with our own `ToggleStyle`: off draws the present line, on draws the next one, so the words change without
waiting for a reload. Its frame is the figure's column (at least 64 pt wide, from the line's band to the ground); the style draws the line as an
overlay that reaches beyond that frame. It is a sibling above the moving picture and never contains the timer lanes. VoiceOver hears a button,
"Why" / 原因, with the present fact as its value, not a switch that is off. The control sits behind one small type so that `Button(intent:)` can take its
place if the phone shows a fault.
State: App Group key `widget.tap`, JSON `{day, size, count, at}`; every tap adds one. Facts: pure `WidgetFacts` (new,
`Sources/WidgetCore/WidgetFacts.swift`, with its own copy list).
Timeline after a tap at t: an entry at t with the fact, an entry at t + 10 s with the day's sentence, then the normal entries.
The reason must travel with the picture: `SceneParameters` gains `figureAgeCause: FigureAgeCause?` (new enum in `Sources/VitalsCore/`, the raw values of
`DailyFigureAge.Reason`; optional, not encoded when nil), filled where `SceneService.recordedFigureAge` reads the level. So a reason can never be
yesterday's.

**3.8.3 He keeps walking by day.** Today he sits after ten still minutes, so most of a desk day is a still picture. One pure rule, in SceneEngine so that
the app and the widget share it (`SceneParameters.walkingByDay(focusActive:)`): posture standing or reading, no focus session, not recovering after a workout,
energy band high or steady, becomes walking. He sits only for a reason: a focus session, low energy, a Very low morning, after a workout, near bedtime
(`PostureMapper` already separates those as `.resting`). Apply it once, before the view reads the parameters, so clip, ground contact, shadow and spoken
label agree. The child plays his plain walk loop by day, not the walk, stop, stretch sequence: that sequence stops for 3.5 of every 10 seconds,
which is what Roger described. No new drawing and no font bytes. VoiceOver says "walking"; no text anywhere may claim that the person is walking now.

**3.8.4 The rest of the picture**

- Reduce Motion and Always-On show the clip's first frame in the same light picture, held still, with the line; a tap still answers.
- The tester's status line and the other layout with the focus button leave the Beta (Internal keeps them).
- The add-widget gallery shows him with "Take a 25-min walk". Description: "Your recovery and energy in one moving picture. Tap him to see why." becomes
  "Your recovery and energy in one moving picture. Tap for why." / 恢复和精力，都在一幅会动的画里。点一下看原因。 The name "Hillside Walker" / 山坡小人 stays.
- The figure is no longer faded. `SceneComposer.figureOpacity` paints him at 70% when the body-age range is 3 years or more to a side, which is nearly
  everyone without a lab value. That is the range drawn as a pale person. Always 1 from SceneEngine 3.15.0.
- Tinted and clear styles: the line is plain full-strength text. StandBy: as small. A locked phone that hides private content hides the line
  (`privacySensitive`). Lock Screen sizes: unchanged.

**3.8.5 Second step, only after the phone check on 3 January:** the grown-up and the older man get up from a seat, stand, look and sit again once a minute
(baked from the approved transitions in `tools/widget-bake/drawn-ages`), and the thing a fact names answers (sky piece 1.0 to 1.08, eased, held during the
fact). Conditions in 6.5.

### 3.9 Settings and privacy

| Row | English | Chinese | What it does |
|---|---|---|---|
| first row of the index | How it works | 怎么看这幅画 | opens the sample Home in mode "choosing", full screen; its left button reads "Close" 关闭 |
| Scene & focus | Show body age | 显示身体年龄 | ticked by default. Off hides the number and its card. |
| Scene & focus (Beta) | Moving widget | 会动的小组件 | the emergency stop, under a plain name |

- One body-age switch instead of two. Ticked means neither stored preference hides it. Unticking writes `hidesAgeLine = true` and leaves
  `bodyAgeOptOut` alone, because that one also freezes the daily figure as a grown-up. Ticking clears both. No migration.
- The other rows marked "(beta)" (figure preview, widget clip, start times) appear only in Internal (`LONGROAD_MOTION_TEST`).
- Nothing in the app is veiled. The reset that hid body age on leaving the app is removed. Backup passphrases and the WHOOP secret keep their dots.
  Lock Screen, notification previews and screenshots follow iOS. No Face ID, no app-switcher cover.

### 3.10 Round two: what the second test and the drawn screens changed

The same three people answered the same ten questions on pictures of the screens of 3.1 to 3.9 (results:
[research/2026-12-24-first-time-user-test.md](../research/2026-12-24-first-time-user-test.md), "Second run"). The hill, the sky and the person went from 5 to 7 up
to 7 to 9, the widget from 2 to 3 up to 7. What still confused all three, and the answer to each:

| They said | Cause | Change |
|---|---|---|
| "High energy, but an old man with a cane who slept less?" | three readings about three different times, and nothing said so | the small label in the key row names the time (a) |
| "Less than what?", "recovery from what?", "See why only says it again" | the answer had no fact | the line under the answer is the fact (b) |
| "Looking old today" beside "3 years younger" | two ages in one list | the Details card shows the hours asleep; only body age speaks of age (g) |
| "It says medium and normal while it is still loading. Is that me?" | the sample's readings stood under "Drawing your own day" | no readings while the person's own day is on its way (f) |
| "Nothing told me the picture could be touched" | true | one line until the first touch (d) |
| "I would never have guessed that icon" | a page icon says "document" | the word Details (c) |
| "Sun looks like today's weather" (widget) | no word about energy | the widget's line starts with the state (h) |
| "No idea what Start focus is" | the button names no time and shows a book | the button says "Focus 40 min" (i) |

**(a) The key row's small labels name the time.** Values as in 3.3 unless given here.

| Cell | Small label | Value |
|---|---|---|
| sky | Energy now / 现在的精力 | High, Medium, Low / 充足、一般、偏低 |
| hill | 7-night recovery / 近 7 晚恢复; where that does not fit at full size, Recovery / 恢复 (`ViewThatFits`) | Good, Normal, Low, Very low / 很好、正常、偏低、很低 |
| him: sleep length, night heart, late bedtime, usual, no single reason, waiting | Last night / 昨晚 | Slept more, Slept less / 睡得多、睡得少 · Good rest, Poor rest / 歇得好、没歇好 · Late to bed / 睡得晚 · As usual / 和平常一样 · A bit better, A bit worse / 比平常好、比平常差 · Waiting / 等数据 |
| him: movement | Yesterday / 昨天 | Moved more, Moved less / 动得多、动得少 |
| him: strain | This week / 这几晚 | Hard nights / 没歇好 |
| him: travelling, unwell | Today / 今天 | Traveling, Unwell / 在路上、身体不适 |

The readings keep their one name everywhere else (Energy, Recovery, You today: pages, Details, VoiceOver). His head is the cell's mark, so the row needs no "You".

The marks are pieces of the picture at 28 pt: the sky's own painted piece, a small road at the day's slope (box of 28; the line from y 9 to 17 Good, 14 to 14
Normal, 18 to 9 Low, 21 to 5 Very low, 1.8 wide, sand `#DCB878` under it), and his head at the day's age. The chosen cell is clearly blue (about `#DDE4F5`), its
value in pen ink, never gray.

**(b) The line under an answer is the fact, and it is the link.** It replaces "See why ›", which stays only where no fact is at hand.

| Touched | Fact line | Chinese |
|---|---|---|
| him, sleep length or usual | %1$@ asleep, usually %2$@ › ("5 h 50 asleep, usually 7 h 36 ›") | 睡了 %1$@，平常 %2$@ › (5 小时 50 分) |
| hill, with a reading | From your heart over the last 7 nights › | 看的是最近 7 晚睡着时的心跳 › |
| sky, when the energy changes later today | Then medium until about %@ › (high, low; "Then medium for the rest of the day ›") | 之后精力一般，大约到 %@ › (充足、偏低; 之后精力都一般 ›) |
| the day's sentence, a walk worked out from the person's own steps | the sentence stays; "That brings today to about %@ steps ›" ("makes" was read as the steps of the walk alone) | 走完今天差不多 %@ 步 › |
| the day's sentence, an easy day because of recovery | the sentence stays; the hill's answer as the fact line | the same |
| everything else | See why › | 看看为什么 › |

The hours asleep are `HomeReadoutsModel.sleptHours(drawn:)`; the usual is the sleep series' own summary, the same value the week's tab prints, read once when Home
has a picture. Both or neither: a fact line never shows half. The day's sentence answers like every other part (first touch the fact, second touch the page);
where it has no fact it opens its page at once.

Lines break after a clause: when a sentence does not fit one line, break after the first of ；/;, 。/". ", ，/", ", ：/": " if both parts then fit one line each, else
wrap as usual. One helper in AppPresentation, used by the headline and the sample's texts; VoiceOver keeps the sentence whole.

**(c) The header's button is the word** Details / 详细数据 (17 medium, the header's ink, a 44 pt target), not the page icon. At accessibility text sizes the icon
returns, with the same spoken name.

**(d) One line until the first touch.** Under the headline: "Touch the hill, the sky or the person" / 点一下山坡、天空或小人. On the sample in mode "looking", and on the
person's own Home from the first picture until a part or a cell has been touched once, at most on the first day. Never again after that.

**(e) No dotted projected mark** ahead of his foot on Home and on the Home Screen widgets. The Steps page keeps it.

**(f) The sample.**

1. First screen: under the headline only "Drawn from your Apple Watch every morning." / 每天早上用 Apple Watch 的数据画成。 The invitation stands where the choices are, in
   the card over them: "Tap one. The picture changes." / 点一个，画面会跟着变 (14 regular, second ink, one line of 18 pt; the card is that much taller in this mode, the
   picture does not move).
2. The three choices look like buttons: a hairline outline, the chosen one blue. A tap on the person while choosing steps to the next day.
3. The stamp "Sample day" / 示例 has an outline of its own, so that it reads as a stamp and not as a date. It stays in every mode.
4. The Health page's title is "Now see your own" / 现在看看你自己的. ("Now draw yours" sounded like homework.)
5. "Change the day" becomes "Try another" / 换一个看看.
6. **Once Health was asked** the card shows the three choices with their line, never readings; the headline is the status sentence of 3.2 ("Drawing your own day now" with
   the thin progress rule, "Wear your watch tonight. Your own day comes tomorrow", and so on); the buttons are the real ones, "Start focus" and "How do you feel?". So
   there is something to play with while waiting, and nothing that could be taken for one's own reading.

**(g) Details and the pages.**

- Card You today: headline the hours, "5 h 50 asleep" / 睡了 5 小时 50 分; second line the cause with the usual: "Less than your usual 7 h 36" / 比平常的 7 小时 36 分少,
  "More than your usual 7 h 36" / 比平常的 7 小时 36 分多, "About your usual 7 h 36" / 和平常的 7 小时 36 分差不多; the other causes keep their sentence. No "old" and no "kid"
  in this list: the seven heads show it.
- Page You today: under the title the reason with its numbers, "You slept 5 h 50. Your usual is 7 h 36." / 昨晚睡了 5 小时 50 分，平常是 7 小时 36 分。 In "Against your usual" the
  sleep row reads "5 h 50, usually 7 h 36", the movement row "4,210 steps, usually 7,900", the heart row keeps its word (it joins three signals). "What it means today"
  holds only the advice; how the figure is drawn stands in the gloss and the folded method, which adds "This is about last night. Body age moves over months." /
  这说的是昨晚；身体年龄要几个月才会变。
- Body age's mark is the heart, not the backpack.
- Body age in Chinese: 比实际的 %2$lld 岁小 %1$lld 岁 / 比实际的 %2$lld 岁大 %1$lld 岁. (小 3 岁（36 岁） was read two ways.) The short line in Details stays 比实际年龄小 3 岁.

**(h) The widget's line starts with the state.** One line, so that the sun is read as energy and not as the weather. Pure function with a table test; widths at 14 pt
against the 150 pt of the small widget.

| Case, first match wins | English (width) | Chinese |
|---|---|---|
| easy day, hill Low | Low recovery: take it easy (137) | 恢复偏低，今天轻松点 |
| easy day, hill Very low | Very low recovery: easy day (148) | 恢复很低，今天轻松点 |
| easy day, any other cause | Take it easy today | 今天轻松点 |
| energy Low, bedtime advice | Low energy: bed by 10:45 PM (156, scaled 0.96) | 精力偏低，10:45 前睡 |
| energy Low, ends today | Low energy until 5:15 PM (134) | 精力偏低，到下午 5:15 |
| energy Low, to the end of the day | Low energy this evening (from 5 PM) (131), else Low energy today (96) | 今晚精力偏低，今天精力偏低 |
| walk | High energy: walk 25 min (138), Medium energy: walk 25 min (157, scaled 0.95) | 精力充足，走 25 分钟；精力一般，走 25 分钟 |
| carry on | High energy: carry on (117), Medium energy: carry on (136) | 精力充足，照旧就好；精力一般，照旧就好 |
| outdoor cardio | High energy: get outside (135), Medium energy: get outside (154, scaled 0.97) | 精力充足，出门动动；精力一般，出门动动 |
| sleep advice while High or Medium | High energy until 2:45 PM (141), Medium energy until 2:45 PM; to the end of the day: High energy today, Medium energy today | 精力充足，到下午 2:45；今天精力充足 |
| no sky reading | the day's sentence as on Home | the same |

The line changes when the sky does, because the timeline has an entry there already. So the widget also says something new two or three times a day. The facts after a tap
(3.8.2) stay as they are. Size 14 on the small widget, 16 on the medium one (band 10 to 30 pt). The sky's piece: small centre (0.82, 0.375), size 0.135 (25 December, 05:00 in Seattle; at (0.79, 0.37) and 0.165 the running grown-up and the child's stretch reached into the sun); medium centre
(0.80, 0.33), size 0.165 (3.12).

**(i) The focus button** (Roger's yes on 25 December, about 11:14; asked because he had wanted it as it was on 28 November). "Focus 40 min" / 专注 40 分钟, with the length of the
day's own rhythm (25 to 50) or the person's own from Settings, and a timer for a mark where the open book was. Nobody in either test knew what "Start focus" does.
- The press gives what the button says: a session's first stretch always has that length, and the personal comparison varies the walks and the stretches after it (Experiment 1.3.0,
  [the paper](2026-12-25-focus-first-stretch.md), which also has the price: it learns more slowly which length suits somebody).
- What the button showed when it was pressed holds, also when the morning's settlement turns the hill in between. Settings' walk-rhythm table shows the same minutes, a settled comparison's among them.
- "Start focus" stays while a workout is recognised (that session has no stretches) and on the widget (it does not know the person's own times), with the same timer.
- Two sentences go with it: under the first session, where its lengths do change, "After this stretch the lengths change a little, so Longroad learns which rhythm suits you …"; under the switch in Settings, "After the
  first reading block, lengths vary a little …".

**(j) A focus session on the scene Home speaks like the rest of Home** (lane F, after lane C's key row; the classic Home keeps its session card). Today's session card stands over
the buttons, about 200 pt high with its first-use text, and covers his legs; the headline goes on saying what the day is for. Instead:

- **The headline is the session**: "Focus until about 10:20 AM" / 专注到大约 10:20, and under it "When the page is full, walk 10 min" / 这一页写满，就走 10 分钟. In the walk: "Walk until about
  10:30 AM" / 走到大约 10:30, "Then back to it" / 然后接着专注 (not on the last walk before the limit, which nothing follows). In a workout: the present title and hint. The end is `panel.progress.interval.upperBound` to the nearest five minutes (`ApproximateClock.fiveMinutes`, new beside `quarterHour`: a quarter of an hour is too coarse for a stretch of 25 to 50 minutes). A touch on the sky, the
  hill or him answers as on any day, and the session's headline comes back after 8 seconds.
- **The session row takes the key row's place in the foot card, at the key row's height** (52 pt): on the left two lines as in a cell, "Focusing" / 专注中 and "Since 9:40 AM" / 9:40 开始; on the
  right the shape that fills (the page, the road, the trail of `SessionTimers`), 40 pt high, its spoken progress word unchanged. Nothing stands over the picture, so he is whole on every slope.
- **How the stretch felt** (`WalkBreakRating`) takes that row for the walk until it is answered or the walk ends: the question over the five figures in their compact size (74 pt in all).
- **First time only**, where the blue line of an answer stands: "Remind me to stand up ›" / 到点提醒我起身 › (3.7). The two first-use texts (`focus.firstUse.*`) go from the scene Home.
- "End focus" stays where "Start focus" stood.

### 3.11 The hill is one straight line, and English comes first (Roger, the night of 24 December)

Roger, on the first pictures: "你这个坡度的话，它只有一小段坡，我想整个坡贯穿这个平面。… 比如说上坡就是从左边端到右边端都是一个上坡，而不是说一个平面然后折线，这样的话看着不太干净。" And: "我们是要以英文为主体，你甚至没有中文版的都没什么关系。"

**English first.** Screens, pictures, videos and texts are designed and measured in English. The Chinese catalogue stays complete, in plain words, without time spent on
polishing it.

**The rule.** In every family with a ground, the ground line is one straight line from the canvas's left edge to its right edge, at the slope's own angle, through the
road he walks. No level run-in, no level top, no corner. It was three pieces: level to u = 0, the slope to u = 1, level to the edge.

**What stays exactly as it is:** the four angles (-6, 0, 11, 18 degrees), the road (`groundStart` to `groundEnd`, the range he walks), his size, his feet on the ground,
the baseline under the road's low end, the grabber's place. So he stands where he stood; only the two level pieces turn into slope.

**What changes** (all of it in `Sources/SceneRendering`, and its copy in `tools/watercolor-art/scene_picture.py`):

| Where | Change |
|---|---|
| `PlaceholderLayout.groundPolyline` | two points, x = 0 and x = width, on the line through `groundStart` at the slope's gradient; one small function `groundY(at x:)` that every user of the line's height reads |
| `hillTop`, `groundLowY` | from that line's two ends |
| the landing under the drawn widget's figure (`SceneDrawnLanding`, `groundPolyline(landing:...)`, `groundPolyline(landingAt:...)`) | removed with its tests: it only straightened the line where the road turned, and the road no longer turns. `figureShear` stays |
| the sky's piece on its own side | keeps clear of the line by rule: its x is the family's `weatherCenterX`, or less where the line would come nearer to its centre than 0.95 weather sizes + 4 pt (measured at right angles to the line) |
| medium widget | sky's piece at (0.80, 0.33), size 0.165; `topMarginY` 0.06 to 0.19, so that his head stays under the line of text on every slope (he then walks the first third on the steepest hill, which is a day he mostly sits) |
| small widget | sky's piece at (0.82, 0.375), size 0.135 (lane H, after the app probe; lane E's first numbers were (0.79, 0.37) and 0.165) |
| rectangular Lock Screen widget | the angles times 0.55 (`slopeScale`, 1 for every other family): 72 pt of height leave no sky over a true 18 degrees across 160 pt. The four tiers stay apart |
| the unlearned hill | the same line, dashed as today |

**Checked on paper** (the line's low point over the foot card with its new row, steepest hill): 34 pt on 375 x 667, 33 on 390 x 844, 33 on 402 x 874, 50 on 440 x 956. Small widget at 18
degrees: the line runs from 151 to 96 of 170 pt, the sky's piece ends at 90 and is 17 pt clear of it. Drawn with the app's art for all four slopes, small, medium and Home.

**Checks to change:** the layout's tests (the line has two ends on the canvas's edges and no other point, on every family, slope and size; the road's ends lie on it), the
sky's clearance for every family, slope and place on the road, the app probe and `check_scene_picture.py`. One SceneRendering version, one paragraph, new fingerprints
where a picture's description changes. New decision D-UI-26 (the lead writes it at the merge).

### 3.12 Round three: what the third test changed (25 December)

The same three people on 19 English pictures of round two with the straight hill, a focus session and the feeling sheet
([the test](../research/2026-12-24-first-time-user-test.md), "Third run"). The picture itself now reads (7 to 9 of 10 everywhere). What still failed, and what we do. Wins over 3.1 to 3.11.

**(a) The widget: one touch answers, the next opens the app** (lane E). All three expected a touch to open the app, were surprised that the words changed, and would touch again "still trying
to open the app". So the widget keeps the rule Home has: the first touch answers, the second opens that reading.

- At rest the control stands over him as planned. Touched, the line answers at once. The entry that carries the answer (10 s) has **no control**: a touch anywhere, on him too, opens the
  app. Where it costs little, the app opens on the same answer (the widget's URL names the part, Home answers as if that part had been touched); else on Home.
- A quick second touch before the reload runs the intent once more: while an answer stands it changes nothing.
- Which line answers: the one that is not standing (his reason, or the day's line), then recovery, then energy, one further with each first touch; from the start again after 30 minutes
  or on a new day.
- **In the morning the line says why he looks so.** On a day when he is a child or an old man for a known reason, the line from the morning's settlement until 11:00 (two hours when the
  settlement came after 9:00) is that reason, then the table of 3.10 (h). It is the first thing anyone asks about an old man on a phone, and the sentence people repeat.
- **Cause first,** as a sentence (widths at 14 pt): "Slept less, so old today" (122) · "Poor rest, so old today" (119) · "Late to bed, so old today" (131) · "Moved less, so old today" (131) · "Hard nights, so
  old today" (136) · "Slept more, so a kid today" (139) · "Rested well, so a kid today" (142) · "Moved more, so a kid today" (148). Chinese the same way round: 昨晚睡得少，今天显老 · 昨晚没歇好，今天显老 · 昨晚睡得晚，
  今天显老 · 昨天动得少，今天显老 · 这几晚没歇好，今天显老 · 昨晚睡得多，今天像小孩 · 昨晚歇得好，今天像小孩 · 昨天动得多，今天像小孩. Without a known reason: "Looking old today", "Like a kid today". Unwell, travelling and the usual self as in 3.8.2.
- "Tap for why" stands only under the day's line, never under his reason.

**(b) The first screen shows Rested, and Rested is the chosen cell** (lane D), as 3.1 has it: the child runs down an easy hill in the sun. The preview had opened on Usual: a flat road under a
cloud, "no hill at all", "a weather forecast".

**(c) Waiting is not a question** (lane D). While their own day is being drawn, all three took Rested, Usual and Worn out for a question about themselves. In that mode the line over the choices says
"Samples to look at while you wait" / 等的时候，看看几个示例 (in every waiting case of 3.2), and no choice is marked until one is touched. If the first import knows how far it is, the thin rule shows it;
no minutes are promised.

**(d) "Tap the road, the sky or the person"** / 点一下路、天空或小人 (lanes C and D), because on a flat day there is no hill to touch. (It said "Touch" until 25 December, 04:55: the iPhone's word is "tap", and the
widget's hint and the sample's prompt say it already.) Answers keep their word (flat road, easy hill, steep hill).

**(e) "Try another day"** / 换一天看看 instead of "Try another" (lane D).

**(f) The sample's steps fit its clock** (lane D): 6,240 steps by 10:30 was read as a mistake by all three. At 10:30: Rested 3,240 so far, about 9,100 by bedtime; Usual 2,610, about 8,300; Worn out
1,180, about 5,000. His place on the road follows from them as on a real day.

**(g) Focus** (lane F).
- Under the headline "Then walk 10 min" / 然后走 10 分钟. "When the page is full" meant nothing to anyone; the page that fills needs no words.
- The first-time link is "Remind me then ›" / 到点提醒我 ›: "Remind me to stand up" sounded as if the reminder were already on.
- The mark of "End focus" is a filled square. The outline was taken for a tick box.
- The button: all three would touch "Focus 40 min" with a timer (sure 9 of 10) and not "Start focus" with a book ("reading", "meditation", "Do Not Disturb"). Roger's yes came on 25 December (3.10 (i)).

**(h) Details and the pages** (lane F).
- The card You today is called "Last night" / 昨晚, like its cell on Home. The page behind keeps its title.
- The card Body age is built like the others: title the number, "33" with a small "yrs" / 33 岁, second line "3 years younger than your real age, 36".
- "Last night's heart" says which way is good: "Calmer than usual" / 比平常平静, "About as usual" / 和平常差不多, "Less calm than usual" / 没有平常平静.
- Body age, one quiet line under the number's sentence: "This moves over months. The picture shows last night." / 这个数几个月才动一点，画里说的是昨晚. In three runs everyone stumbled over "old today" beside "3 years
  younger", and nobody opens a folded row.
- "Your energy answers help the app learn you." / 你的回答会帮它更懂你的精力. "Tune the forecast" was taken for the weather.
- **Five faces instead of five hikers** in "How do you feel?", the session's rating, the stretch's rating and the Live Activity: the hikers with hat and pack are "a different person", and the Live
  Activity shows them without a word. Drawn with the same pen (`tools/notebook-icons/marks_figures.py`; a round head, two eyes, one mouth: turned down, slightly down, level, smiling, an open smile), in
  the same boxes under the same names (`figure-rate-*`), so nothing else changes.

**Not changed.** Home gets no second line that says why he looks old, although all three wondered: they wanted to touch him to find out, and the answer was "the clearest screen". Roger took such a line away
on 28 November. "Recovery" stays the name (sure 7, 7, 9 of what the hill tells). For later, for the advice itself: a runner wants to hear whether today is a day to run.

### 3.13 Round four: the widget says your number beside your usual, and one touch names the whole picture (25 December)

Four more runs, of the widget alone ([the test](../research/2026-12-24-first-time-user-test.md), runs four to seven). With 3.12 (a) as it was, "What does the widget tell me?" stayed at 6 (4 for the widget without the
app behind it): the first touch gave "another sentence, never the one I wanted". What everyone asked for in the end, in the words of one of them: "every first touch shows my number beside my usual, like sleep
does". Wins over 3.8.1, 3.8.2, 3.10 (h), 3.12 (a) and the hill's fact in 3.10 (b) wherever they differ. *First written at 03:55 (Seattle); (a), (b) and (e) changed at 04:20 after run seven.*

**(a) At rest: one line, with the number where there is one** (lane E). In the morning (until 11:00, or two hours after a settlement later than 9:00) the line is last night:

| The morning's record | English (width at 14 pt, room 150) | Chinese |
|---|---|---|
| a child, slept longer | Slept 8 h 20, so you’re a kid (145) | 睡了 8 小时 20，像小孩 |
| old, slept less | Slept 5 h 50, so you look old (148) | 睡了 5 小时 50，显老 |
| **the same age as the morning before**, for the same reason (slept longer, slept less) | the plain pair: Slept 5 h 50, usually 7 h 36 (139) | 睡了 5 小时 50，平常 7 小时 36 |
| the usual self | Slept 7 h 30, as usual (111); if the two differ by more than 30 minutes: Slept 6 h 40, usually 7 h 36 (141) | 睡了 7 小时 30，和平常一样 · 睡了 6 小时 40，平常 7 小时 36 |
| a child, another reason | Rested well, so you’re a kid (144) · Moved more, so you’re a kid (150) | 昨晚歇得好，今天像小孩 · 昨天动得多，今天像小孩 |
| old, another reason | Poor rest, so you look old (134) · Late to bed, so you look old (146) · Moved less, so you look old (146) · Hard nights, so you look old (151) | 昨晚没歇好，今天显老 · 昨晚睡得晚，今天显老 · 昨天动得少，今天显老 · 这几晚没歇好，今天显老 |
| slept longer or less, without the two numbers | Slept more, so you’re a kid · Slept less, so you look old | 昨晚睡得多，今天像小孩 · 昨晚睡得少，今天显老 |
| the usual self without the numbers, no known reason, unwell, travelling | the day's line; else as in 3.8.2 | the same |

The joke is for the first morning ("funny once", "not five mornings running"); from the second one on he is still old, and the line is the plain pair.
Hours stand beside "so you're a kid" and "so you look old" only when the two are more than 30 minutes apart; nearer than that the same night is "as usual"
on other mornings, so the line is the reason without them (25 December, after the outside review).

An easy day that the hill asks for, on a morning of the usual self, keeps the day's line: "Low recovery: take it easy". **From eleven o'clock the day's line stands, in the words of Home**: "Take a 25-min walk" / 出门走 25 分钟.
"Medium energy: walk for 25 min" is gone: "advice, or all I have energy for?".

Hours as on Home, without "min": "5 h 50", "8 h", "7 h 05". "So you look old", not "so old today": it was read as "very old", and nobody was sure that the old man was meant to be them.

**(b) One touch answers the line and names the whole picture.** For ten seconds:

- **The line** becomes the person's number beside their usual, for what the line was about:

  | The line at rest | After the touch (width at 14 pt) | Chinese |
  |---|---|---|
  | last night, for the hours | Slept 5 h 50, usually 7 h 36 (139); where that pair stood already it stays | 睡了 5 小时 50，平常 7 小时 36 |
  | last night, for another reason, or without the two numbers | it stays: two readings of one night never contradict each other | the same |
  | "Low recovery: take it easy", "Very low recovery: easy day" | Recovery 12% below usual (143). Only from 5 % below; without the number, or on a day the hill is steep for another reason, the line stays | 恢复比平常低 12% |
  | "Take a 25-min walk" | 5,800 steps a day, goal 8,000 (155, scaled 0.97): their typical day and the goal the walk's length comes from (6,000 from sixty). Only where these steps gave the walk its length and are under the goal; else last night's pair | 平常每天 5,800 步，目标 8,000 |
  | any other (to bed, carry on, outdoors) | last night's pair, where there is one; else the line stays | the same |

  It was "Heart rested less this week" for an hour: a scare for all three ("is something wrong with my heart?"). The heart is named on the Recovery page only, where there is room to explain it.
- **By the sky's piece**: "High energy", "Medium energy", "Low energy" / 精力充足 · 精力一般 · 精力偏低. No word without a sky reading.
- **In the hill**: "7-night recovery: good", "… normal", "… low", "… very low" (125 at 12.5 pt) / 近 7 晚恢复：很好 · 正常 · 偏低 · 很低: the words of Home's key row. The nights have to be there: "awful night, normal recovery?" was asked
  by all three until the app told them that recovery covers a week. On a dashed road "No recovery reading" / 没有恢复读数; while last night is still on its way,
  which the picture shows by its empty sky, "7-night recovery: waiting" / 近 7 晚恢复：等数据; nothing where the line itself says why.

Where a word stands says what it explains, so the words are short and nothing covers him (D-UI-23). There is no round of answers any more: every touch gives today's three. The count is kept for the hint only.

*Places.* Small: energy 12.5 pt, 28 to 43 pt from the top (the hint's band), at the 10 pt margin on the piece's side, so right above it; recovery 12.5 pt, 6 pt above the bottom edge, 12 pt from the left edge on a
flat road and downhill, from the right edge uphill, where there is more hill. Medium: 14 pt; energy beside the piece, toward the middle, at its height; recovery 7 pt above the bottom edge, 16 pt from the
side. A pure function with a test over the four slopes, his whole road, the three ages walking and seated, both sizes and every word in both languages: no word meets him, the sky's piece, the pencil line, another
word or the edge. If Dynamic Type or a language needs it, the words scale to 0.85 before anything moves.
As built (`SceneLinePlaces`; [the pictures](../reviews/media/2026-12-25-clear-widget/words.jpg)): on the medium widget there is no room beside the piece at four places in ten, because he passes there or the steep hill ends the
sky. The word then stands, in this order, under the piece (lower than the sun sinks at dusk), on its outer side as high as the hill asks, or over it in the line's own band. Both words keep 0.85 of
their size or more, but for a few steps of a run on the small widget's steepest hill (0.58). At the end of a steep road a runner's hair comes into the line's band; the line then stands up to 5 pt higher.

**(c) The control lies over him and over the words** (the line and the hint), because people touch the words that say "tap". While the words stand there is no control, and a touch anywhere opens the app on
what the line at rest was about: last night on him, low recovery on the hill, a walk on the road, energy on the day.

**(d) The hint** is "Tap for more" / 点一下看更多, under every line at rest, until three touches were answered.

**(e) What travels with the picture**, all optional, left out when nil, in the same SceneEngine 3.15.0; each number is Home's own, from one rule in one place:

- last night's hours asleep and the person's usual, both or neither (`NightHours`, `Insights.UsualNight`);
- how far the seven nights stand from their usual, as a share: the exponential of the week's mean less the middle of the usual band, less one (one function on `ReadinessSummary`, in Insights);
- the typical day's steps and the goal, only where they gave today's walk its length (lane C's rule, `HomeUsuals.typicalSteps`; it moves to AppCore, so that both can read it);
- whether his age is the morning before's, for the same reason (from the record before today's, at most two days old).

His age, its reason and these numbers travel only while that night is last night (3.14 (a), `AppCore.LastNight`). The snapshot carries the moment
it ends (`SceneSnapshot.lastNightUntil`), so that what Home prints of the night's own report (the hours, the bedtime, the sleeping heart rate,
the steps before it, the day's advice) falls silent with the picture, without a refresh too. The week's recovery stays on Home, which reads it
from the same report over seven nights; the widget says it only beside the day's advice, and a picture without last night has none.

**(f) VoiceOver**: the control is a button, "What the picture says" / 画里说了什么. Its value is the line and right after it the whole answer, so nobody has to
find in ten seconds what a touch put there (25 December, after the outside review); after the touch it reads the line and the two words as one text.

**(g) Home says the same numbers** (lane C):

- under the day's sentence "That brings today to about 8,300 steps" / 走完今天差不多 8,300 步 ("That makes about 9,100 steps" was read as "25 minutes is 9,100 steps?");
- under the hill's answer the share instead of the heart: "12% below your usual over the last 7 nights", "9% above your usual over the last 7 nights", within 5 % "As usual over the last 7 nights" / 最近 7 晚比平常低 12% · 高 9% ·
  和平常一样. Where the share is not at hand, or says another thing than the hill (the slope is held for a few days), "From your heartbeat while asleep, last 7 nights" / 看的是最近 7 晚睡着时的心跳.
- the heart leaves Home's answers about the night as it left the widget: "You rested well, so you're like a kid today" / 昨晚歇得好，今天的你像个小孩, "You rested poorly, so you look old today" / 昨晚没歇好，今天的你有点显老
  (they were "Your heart rested well, …" and "Rough night for your heart, …"). They are the words of the key row's own cell, "Good rest" and "Poor rest". The number, "Sleeping heart rate 58, usually 54", is on the page
  (lane F), with room to say what moves it.
- the key row's label keeps its nights on every phone from 375 pt: "7-night recovery" is drawn down to 0.9 of its size (78 pt of 76 on a 390-pt phone, of 71 on a 375-pt one) before it gives way to "Recovery".
- The sample's days (lane D) carry a share too: Rested 9% above, Usual as usual, Worn out 21% below.
- The Recovery page (lane F) opens with the same share, and answers "should I worry?" in one line: it moves with short nights, stress and hard training, and it is no medical reading.

---

### 3.14 After four independent reviews (25 December): what a person must never be told

Four readers who had not built any of it went through the joined tree: the first launch and what is stored, Home and Details, the widget, body age. The
rules below come from what they found; each was checked against the code first. Where an earlier section says otherwise, these hold.

**(a) "Last night" is last night.** A settled night counts as last night for 20 hours after its main sleep ended (`AppCoreConstants.Scene.maximumAwakeSpan`).
After that nobody prints its hours, and the person is the grown-up again, with "Last night: Waiting" on Home. The hill stays, because it reads seven
nights, and the sky stays, because it is today's own forecast. A day without the watch is a day like others, not a dashed road. The two hours stand for
"slept less" or "slept more" only when they are more than half an hour apart, on every surface: inside that a night is "as usual".

**(b) On the first day the sample stays** while the only settled picture is of a night that had been over for more than 20 hours when the history was read
(`AppCore.FirstDayPicture`). "Your own day comes tomorrow" must not be followed by a picture of last Monday.

**(c) Home always has a headline.** On a day without advice it is what the person would answer to a touch ("You slept less, so you look old today"); without
a reading of the person, the sky's answer; without that, the hill's. The advice of the walk opens 42 days after the first scored night, so for
somebody new this is most days. The line that says the picture can be touched stands under it on its one day, and that day counts only when the line
was drawn.

**(d) "That brings today to about 8,300 steps" is today's sum:** what the Steps page expects by bedtime, plus the walk. A typical day stands in only where
there is no such number.

**(e) "Waiting" only for what will come.** The Recovery cell says "Learning" while the person's usual is being learned and "No reading" on a day that will
have none.

**(f) The widget before the first settled night** says "Waiting on sleep data" until 14:00 and "Wear your watch to bed" / 今晚戴着表睡 from then on (Home's
"Wear your watch tonight" is one letter longer than the small widget's line holds). Where this morning's sleep is on record and only has to settle, the
first sentence stays. It names WHOOP only to somebody whose nights come from one. A time it names is never already past: its line stands until the energy
changes, so the end is said to the quarter hour it falls on or the next one ("High energy until 3 PM" for 2:50). Home and Details go by the same rule
(`ApproximateClock`), so a person never reads 2:45 in one place and 3:00 in another.

During a focus session its line is the session's, whatever the hour: "Focus until 10:22 AM" / 专注到 10:22, "Walk until 10:32 AM" / 走到 10:32. The stretch is
planned, so its end is said to the minute; Home, whose words follow the clock, says "about 10:20 AM". Where no end is known, and in a workout, "Focusing" and
"Exercising", the Live Activity's words. A touch leaves this line and names the sky and the hill, and says nothing of last night. The painted widget's caption
is the session's as well.

**(g) No means no, in every state:** nothing reads Health before the first screen is answered, nor after "Look around first", a deletion and an unlock of
the phone included. Whoever refuses in Apple's sheet reads "No nights found yet" with "What do I need?", not "Add your birthday and sex". Whoever allows
it later gets the 90 days behind it. Where Apple's sheet goes away without an answer (swiped away, or the phone locked under it), nothing is on its way:
Home stands as after "Look around first", and "Use my data" brings the sheet back; the app does not by itself. "What do I need?" names heart rate beside
sleep, because a night without it never counts, and Settings, You offers "Use my data" while nothing has been read.

**(h) Body age** stands under the week it is from ("Week of Dec 21"), not under a day on which it was not worked out. In the first week of a new formula
the quiet line under the number is "New formula, so your number may have jumped. From here it moves over months." Somebody whose birthday or sex is not
in Health is asked for them, not for a week of nights. The two timelines of the public build's first days have body age after a week of nights.

## 4. The body-age formula: AgeEngine 3.8.0

One release or none. Dropping a discount without changing the reference would make the typical US wearer read about 3 years older.

### 4.1 What changes and why

| Today (3.7.0) | 3.8.0 | Why |
|---|---|---|
| second discount w: 0.6, 0.6, 0.5 | c: 0.8, 0.9, 0.8 | w was a judgement on top of r, which already removes the overlap. c says one thing only: how well a watch reading stands for the true value. It is our judgement, and Methods says so. |
| total times s(age), 1.0 to 0.7 | no s | s turns an age difference into years of life left. That belongs to the step ladder (microlives), where it stays. |
| fitness compared with HUNT, fit Norwegians | FRIEND 2015 treadmill medians | It is the registry Apple names for its own Cardio Fitness levels, so the two apps agree. |
| fitness counts 0 after 28 days without a reading | the last reading holds for 90 days | Otherwise a winter without outdoor walks pulls everyone back to their real age. |

Unchanged: r (0.90, 0.75, 0.85, 0.55), b = 0.09, every hazard ratio, the sleep-regularity curve, the sleeping heart-rate references (60, 64), the walking-speed
weight by age (0, 0.3, 0.5), the clamp of 10 years, the weekly rhythm. Refused: any offset, multiplier or spread added for effect.

### 4.2 The arithmetic

```
delta = clamp( V + H + R + W , -10 , +10 )

V = 0.90 x 0.80 x ln(0.87)/0.09 x (vo2 - ref(sex, age)) / 3.5        = -0.318313 years per mL/kg/min
H = 0.75 x 0.90 x ln(1.12)/0.09 x (hr - 60 men, 64 women) / 10       = +0.084997 years per bpm
R = 0.85 x 0.80 x ( lnHR(SRI) - lnHR(81) ) / 0.09                    from -0.5206 (SRI 89.8 and above) to +2.1743 (65.1 and below)
W = 0.55 x w(age) x ln(0.88)/0.09 x (speed - 1.3) / 0.1              w = 0 under 50, 0.3 from 50, 0.5 from 65

shown = round(delta), half away from zero, then the integer lag, then raised if needed so that real age + shown >= 18
body age = real age (whole years) + shown
```

vo2 is clamped to 15 to 80 (after the lab offset), hr to 40 to 90, SRI to 60 to 95, speed to 0.8 to 1.6, as today.

ref(sex, age), linear between anchors, flat outside:

| Anchor age | 25 | 35 | 45 | 55 | 65 | 75 |
|---|---|---|---|---|---|---|
| Men | 48.0 | 42.4 | 37.8 | 32.6 | 28.2 | 24.4 |
| Women | 37.6 | 30.2 | 26.7 | 23.4 | 20.0 | 18.3 |

Source: Kaminsky LA, Arena R, Myers J. Mayo Clin Proc 2015;90(11):1515-1523, doi 10.1016/j.mayocp.2015.07.026, Table 3, treadmill, 50th percentile.
**Checked against the paper on 24 December 2026 (Lead):** all twelve medians, read by a script from the official copy of the author manuscript (National Library of
Medicine, PMC4919021, Table 3), match this table cell for cell; the record is
[research/2026-12-24-fitness-reference-check.md](../research/2026-12-24-fitness-reference-check.md). No screenshot is needed from Roger.
The registry's 2022 update is 1.5 to 4.6 lower and would flatter everyone. We keep 2015 because Apple's levels rest on it.

### 4.3 When there is a number

One rule for every reader of the number:

- **No number** if fitness or sleeping heart rate is not counted (no fitness reading in 90 days; no observed heart rate), or fewer than 7 scored nights.
  In code: `WeeklyAgeUpdater` returns `isCalibrating = true` and `displayedDelta = nil` whenever the fitness contribution is greyed, even for a person who has
  been shown a number before; the lag state is not advanced.
- **"Early"** from 7 scored nights and one fitness reading until the gate opens (`CalibrationGate`: 21 nights, 3 fitness readings of which 1 in the last 8 weeks,
  4 weeks of sleep regularity). Walking speed no longer holds the gate for people under 50; the 8-week waiver for fitness is removed.
- **First number the day the rule is met**, not on the next Monday: while the stored estimate has no number, `AgeService` works it out again once per new cycle.

Error of the first number at 7 nights and one fitness reading: about 0.4 to 1.0 years (simulated), small against a spread of 2.9.

### 4.4 What people will read

Simulated US wearers (200,000 per age and sex, equal weights; `tools/age-sim/simulate.py`, run again on 24 December, the same figures):

| | Today | 3.8.0 |
|---|---|---|
| spread (SD) | 1.8 years, centred at +2.0 | 2.9 years, centred at +0.1 |
| within 1 year of the real age | 38% | 40% |
| exactly the real age | | 14% |
| 5 or more years older | 9% | 7% |
| 5 or more years younger | 0% | 5% |

Tell Roger plainly: about four in ten will still read within a year of their real age, because many people are average. Men of 25 centre near +1.9 and one in five
of them may read 5 or more years older. If the watch reads a flat 6 mL low, the centre is +1.6 and 17% read 5 or more years older. The preregistration carries
this table for a watch error of 0, -3 and -6.

### 4.5 Expected values for the tests (tolerance 1e-5)

| Person | vo2 | hr | SRI | speed | 3.7.0 | 3.8.0 | shown |
|---|---|---|---|---|---|---|---|
| man, 40, reference + 7 | 47.10 | 52 | 93 | 1.5 | | -3.428716 | -3 |
| man, 40, today's golden inputs | 55.15 | 52 | 93 | 1.5 | -2.449803 | -5.991138 | -6 |
| man, 70, reference + 7 | 33.30 | 52 | 93 | 1.5 | | -4.209919 | -4 |
| man, 36 | 48 | 54 | 85 | 1.3 | -0.305026 | -2.730620 | -3 |
| man, 36 | 55 | 50 | 86 | 1.3 | -2.235510 | -5.351089 | -5 |
| man, 36 | 34 | 64 | 72 | 1.3 | +4.454013 | +3.935902 | +4 |
| woman, 30 | 38 | 56 | 81 | 1.3 | +0.382258 | -1.985057 | -2 |
| man, 45 | 36 | 56 | 80 | 1.3 | +2.253434 | +0.323604 | 0 |
| man, 25 | 42 | 56 | 78 | 1.3 | +2.903804 | +1.842131 | +2 |
| woman, 60 | 24 | 60 | 83 | 1.2 | +1.604392 | -0.983577 | -1 |

References: men 40 = 40.10, 36 = 41.94, 70 = 26.30; women 30 = 33.90, 60 = 21.70. (The Python that made them reproduces the present Swift goldens -2.449803 and
-2.261705; `tools/age-sim/golden.py`.) The four terms of the first row: V -2.228193, H -0.679972, R -0.520550, W 0.

### 4.6 Every reader of the number

| Reader | Change |
|---|---|
| `Sources/AgeEngine/AgeParameters+Metrics.swift` | the three weights; `bodyAgeHoldDays = 90` beside `staleAfterDays = 28`, which the weekly outdoor-cardio action still reads (`ActionConstants.Triggers.vo2StaleAfterDays`) |
| `AgeParameters+Norms.swift` | `friend` table and lookup; `hunt` kept as `Legacy`, for the comparison only |
| `BaselineAgeCalculator.swift` | `center` without s; `shrinkage` stays, `MicrolifeConverter` calls it |
| `AgeIntervalPropagator.swift` | no s; the interval is still computed and stored (Methods, exports), it is no longer shown |
| `WeeklyAgeUpdater.swift`, `CalibrationGate.swift` | rules of 4.3, the floor at 18, the one-time commit below |
| `IntegerLag.swift` | a new entry point that commits the candidate at once |
| `Sources/Ingestion/Age/AgeService.swift` | a stored `_ageLag` row written before 3.8.0 commits the new integer once; recompute while there is no number. Without this Roger would see no change for two weeks: a version change recomputes the week, but the lag returns the old integer for a week it has seen |
| `AgeInputsBuilder.swift` | fitness: mean of the last 60 days; if none, the latest reading of the last 90 days; nothing older |
| `Sources/Ingestion/Reports/SeriesInputsAssembler.swift` `weeklyBodyAge` | leaves out weeks whose `ageEngineVersion` is older than 3.8.0 (numeric string comparison, as `ForecastScorecard` does). Stored rows are never rewritten. The chart says "From this formula on" / 从新公式算起 while it has fewer than 12 weeks |
| Reports, weekly digest, export | read the stored integer; no change |
| Daily figure (child, grown-up, old) | never reads this number; no change |
| `BodyShapeSmoother`, cane at 5 | reads delta; only the placeholder figure draws it; rewrite the comment that ties it to "on par" |
| Figure fade (`SceneComposer.figureOpacity`) | removed in SceneEngine 3.15.0 (3.8.4), else wider contributions would fade more figures |
| Actions | read behaviour years, not body age; no change |
| `Sources/EngineReplayLab/SRIVariant.swift` | reads the sleep-regularity weight, so its years column moves. Rerun `--sri-only` on the Mac; keep the old section as history |
| `Sources/AppCore/Settings/MethodsContent.swift` and `+PublicBuild` | formula, weights, references, hold, first number, no veil, no shown range, no fade; add "Body age compares your fitness and sleep habits with typical people your age and sex. It doesn't predict how long you will live." / 身体年龄是把你的体能和睡眠习惯，跟同龄同性别的典型人群比较。它不预测寿命。 |
| Spec 6.2 to 6.4 | a dated amendment |

### 4.7 The sample person

A man born 20 May 1986, vo2 47, sleeping heart rate 54, SRI 84. At 40 the formula gives -2.925088, shown -3: "37, 3 years younger". `ExampleDay` runs these
inputs through the engine; `releasedBodyAge` and its typed-in contributions go. The number changes by itself if the formula changes, and a test holds page and
engine together.

### 4.8 Order of proof

Commit the constants, this table, the simulation and its three watch errors **before** anyone looks at a real person's new number (CLAUDE.md, preregistration;
new file `docs/plans/2026-12-25-age-engine-3-8-preregistration.md`). Then code. Then Roger sees one table, before and after, and says yes or no.
**Go or no-go on 2 January:** Table 3 is checked (4.2, Lead); what is left is Roger's yes (**given on 25 December 2026, about 11:14**; the table from his own phone comes with the Mac round,
to look at). If it is missing, the launch ships the new display on 3.7.0, and 4.3's
"no fitness reading" state still ships, because without it the page shows the real age back. Never half of 4.1.

---

## 5. What is removed

- The body-age veil in all places: `VeilBox`, `ChartVeil`, `NotebookHubVeiledCard`, `App/Notebook/HatchedVeil.swift` if nothing else uses it, `bodyAgeRevealed`,
  `revealBodyAge`, the reset on background, "Hide on Home again".
- "Likely range", "Early range", the chart band and its legend, "On par with your peers", the calibration checklist (`CalibrationChecklist.swift`, its page section,
  its strings and tests).
- The tutorial pages for night data, notifications and the first weeks from the scene Home's first path; the slope and weather legend cards; page numbers.
- The blank grid-paper Home for new users with its two links, and the sample on the classic Home in builds that use the scene Home.
- "Swipe up for the Notebook" and its measuring code.
- "62% of today's road" in every headline. "46 ms" on the Recovery card (kept on its page).
- The letters under the seven heads. The second word under each slope.
- The widget's tester line and its second layout in Beta. The figure's fade.
- Two of the three "(beta)" rows and the start-times page from Beta.
- Strings nobody uses any more go in the same commit (`tools/strings.py remove`; the dead-key test finds the rest).

Kept on purpose: the focus button's place (its words changed on 25 December, 3.10 (i)); the paper look; the 46 ms on the Recovery page; every stored value and preference; iOS's own privacy settings.

---

## 6. Lanes

### 6.0 How lanes work together

- Each lane has its own branch `claude/clear-<lane>` from `claude/clear-first-minute`, commits small, pushes after every commit, and keeps its state in
  `docs/reviews/2026-12-25-clear-<lane>.md`. Lanes do **not** edit `docs/progress.md`, `CHANGELOG.md` or `docs/specs/ui-design-decisions.md`; the lead does, at each
  merge (new entry D-UI-25, listing what it replaces: D-UI-10 item 7 and A4, D-UI-12's pages, D-UI-14 item 1's veil, D-UI-19 items 4 and 6, the tap
  behaviour in D-UI-23, the visible words of D-UI-24).
- **`Shared/Localizable.xcstrings`.** Never edited by hand. `tools/strings.py add / remove` only, with the merge driver set once per clone:
  `git config merge.xcstrings.driver "python3 tools/strings.py merge %O %A %B"` (`.gitattributes` already names it). Every lane adds keys only under its own
  prefix. **Only lane F changes the value of an existing key**, except the keys listed for lane A. So a three-way merge has nothing to decide. Order of the
  catalogue in every commit is the tool's.

| Prefix | Lane |
|---|---|
| `home.bodyAge.*`, `detail.bodyAge.*`, `detail.gloss.bodyAge`, `detail.legend.bodyAge`, `detail.legend.likelyRange`, `settings.sceneFocus.bodyAge*`, `settings.sceneFocus.hideAgeLine` | A |
| `scene.answer.*`, `scene.key.*` (new), removal of `scene.notebook.handle` | C |
| `scene.sample.*`, `onboarding.start.*`, `onboarding.health.*`, `detail.firstRun.*`, `settings.howItWorks` | D |
| every other `home.*`, `detail.*`, `scene.*`, `focus.*` value | F |
| widget words | none here: `Sources/WidgetCore/WidgetFacts.swift` (lane E); `WidgetCopy.swift` is lane F's |

  No value under `scene.`, `focus.`, `home.` or `detail.` holds a digit today; keep it so: "Last 7 nights" is "Last %lld nights" in the catalogue, and so on. Run `python3 tools/strings.py check` before every push.
- **Identifiers.** The UI-test target compiles `App/Chrome/AccessibilityID.swift` alone, so no lane may split it. The lead adds one block per lane in the first
  commit of the day (names below), so nobody else touches the file.
- **Linux first.** `tools/linux-check/run.sh`, `tools/linux-check/app-typecheck/run-all.sh`, `python3 tools/strings.py check` before every hand-over. Mac time goes to three
  builds only: 29 or 30 December, 3 January, 7 January.
- Screens are judged on rendered pictures in English, light and dark (Chinese only for words that overflow), before they are called done.

**Day 0, the lead (24 and 25 December).** Done in the branch's first commit: the identifiers for every lane (`AccessibilityID`: `Scene.hill`, `keyRow`, `keyCell`, `answer`,
`seeWhy`; `Sample.*`; `Onboarding.healthContinue`, `healthReadsRow`; `Detail.bodyAgeValue`, `figureAgeDayReason`; `Notebook.widgetCard`, `widgetCardClose`; `Focus.remindMe`;
`Settings.howItWorks`), a `Toggle` with an intent in the type-check stubs, the check of Table 3, D-UI-25. Still the lead's: pictures and questions of section 9 for Roger.
The main line's: a baseline Beta of `e3243a37` before this branch is merged, so that new faults can be told from old ones (the last upload on record is 2258.2 of 2 December).

**Merge order:** A, then B when its gate opens, then C's first commit (the parameters D needs), then C, D, E in any order, then F, then G.

### 6.1 Lane A: body age opens (2 days, lands first and alone)

Builds 3.5 on today's numbers, and the one switch of 3.9. It lands first because it removes a parameter from files other lanes edit.

Files: `App/Home/Detail/BodyAgeDetailPage.swift`, `App/Home/Detail/DetailCharts.swift` (`WeeklyAgeChart`, `EarlyAgeChart`), `App/Home/Detail/HomeDetailSheet.swift`,
`App/Home/HomeEntries.swift`, `App/Home/HomePage.swift`, `App/Home/ReadoutText.swift` (body-age functions), `App/Notebook/HatchedVeil.swift`,
`App/Notebook/Hub/NotebookHubSheet.swift`, `NotebookHubToday.swift`, `NotebookHubCard.swift`, `App/Screens/SceneScreenContent.swift`, `App/Example/ExampleHomeScreen.swift`,
`App/Settings/SceneFocusSection.swift`, `Sources/AppPresentation/Settings/SceneFocusSettingsModel.swift`, `Sources/AppPresentation/Readouts/BodyAgeFigures.swift`,
`Sources/AgeEngine/AgeLineText.swift` and `AgeLine.swift` (rendering only).

Tests: `BodyAgeFiguresTests` (words for -3, -1, 0, +1, +6; both languages; no birthday), `SceneFocusSettingsModelTests` (tick clears both, untick writes one),
`AgeLineTests` (stored form unchanged, shown form without range), `HomeLayoutTests`. **First step:** give the UI tests a new sign that the page has loaded
(`AccessibilityID.Notebook.card(...)` for the card, a new `detail.bodyAge.value` for the page), then delete `bodyAgeReveal`, `bodyAgeShow`, `bodyAgeHide`. They are used in `HomeTests`,
`NotebookFitTests`, `LayoutDefectTests`, `PublicBuildTests`, `FreeBuildTests`, `AccessibilityAuditTests`, `ScreenshotTour`, `StoreScreenshots`.

Acceptance: opening the page or the sheet shows the number in the first frame; no string on screen contains "range", "par", 区间 or 持平; one switch in Settings;
card and page fit at 320 pt and at the largest text size.

### 6.2 Lane B: AgeEngine 3.8.0 (3 days, parallel, engine files only)

Builds section 4. Files: `Sources/AgeEngine/` as in 4.6, `Sources/Ingestion/Age/AgeInputsBuilder.swift`, `AgeService.swift`, `Sources/Ingestion/Reports/SeriesInputsAssembler.swift`,
`Sources/AppPresentation/Readouts/EarlyBodyAgeEstimate.swift`, `BodyAgeFigures.swift` (the two states without a number; after A has landed),
`Sources/AppCore/Settings/MethodsContent.swift` and `+PublicBuild.swift` (body-age sections), the preregistration and the spec amendment.

Tests to change: `BaselineAgeCalculatorTests`, `AgeIntervalPropagatorTests`, `WeeklyAgeUpdaterTests`, `AgeParametersTests`, `HuntNormsTests` (plus a new `FriendNormsTests`), `AgeEnginePackageTests`,
`AgeEngineMetamorphicTests`, `CalibrationGateTests`, `CalibrationGateCoversWarmupTests`, `AgeInputsBuilderTests`, `AgeInputsBuilderVO2Tests`, `AgeServiceTests`, `MethodsContentTests`, the version samples in Storage tests.
New: the table of 4.5; fitness at 28, 29, 60, 61, 90 and 91 days; the one-time commit past the lag, and that it happens once; a weekly chart with old and new weeks; 6 and 7 nights; no fitness, then a first
reading; `MicrolifeConverter` bit for bit unchanged. A test that page, report and export carry the same integer.

Acceptance: goldens to 1e-5; the preregistration commit is older than the first code commit; the merge waits for the gate in 4.8.

### 6.3 Lane C: Home answers (3 to 4 days)

Builds 3.3 and 3.4. Owns `App/Home/Scene/HomeScenePage.swift`, `SceneHomeOverlay.swift`, `SceneHomePicture.swift`, `SceneNotebookHandleView.swift`, `NotebookPull.swift`.
New: `App/Home/Scene/SceneKeyRow.swift`, `Sources/AppPresentation/Scene/SceneAnswer.swift`, `Sources/VitalsCore/ApproximateClock.swift`.
Changes: `App/Home/HomePage.swift` (the `top` slot of `HomeActionStrip` and a pass-through in `HomeFooter`, nothing else), `Sources/SceneRendering/WatercolorBackdrop.swift` (the highlight; SceneRendering 3.39.0),
`Sources/SceneRendering/SceneNotebookHandle.swift` (no caption), `Sources/AppPresentation/Scene/SceneHomeSketch.swift`.

**First commit, day one, for lane D:** `HomeScenePage` takes `fixedTime: Date?` and `sample: SceneSampleChrome?` (stamp, choice row or key row, status line, the two buttons), and `SceneHomePicture` and
`SceneHomeOverlay` read `fixedTime` for the picture, the daylight, the words and the geometry. All nil by default, nothing changes on screen.

Tests: `SceneAnswerTests` (every state in both languages; the word table of 2.1; no picture word without its meaning), `ApproximateClockTests` (2:39, 2:52 at 2:50, midnight, 24-hour locales), hit order and target size on four slopes
and four phones, the row's fit at 320, 375, 402 and 440 in both languages, `SceneTextColumnTests` with a two-line answer and "See why", `SceneNotebookHandleTests`. A test that the action on a Very low morning is never a walk
under the headline. UI: tap each part and each cell, second tap opens the page, a drag up from the hill still opens Details, no time limit under VoiceOver, accessibility audit, a large-text picture.

Acceptance: from touch to changed words within one frame of the tick on Roger's phone; the figure and the ground stand on the same pixels as before; nothing over the figure at any size.

### 6.4 Lane D: the sample, the first launch, permissions (4 days, the largest)

Builds 3.1, 3.2 and the "How it works" row. Owns `App/Example/*`, `App/Onboarding/*`, `App/Screens/SceneScreenContent.swift` (after A), `App/AppEnvironment.swift`, `App/AppEnvironment+FirstDay.swift`,
`App/Ports/AppEnvironment+HealthAccessPort.swift`, `App/Home/Detail/FirstRunDetailPage.swift`, `App/Settings/SettingsScreen.swift` (one row), `Sources/AppPresentation/Example/*`, `Sources/AppPresentation/Onboarding/*`,
`Sources/AppCore/Settings/AppPreferences.swift`, `OnboardingFlow.swift`, `App/Debug/DebugLaunchScreen.swift`.
New: `App/Example/SampleHomeScreen.swift`, `Sources/AppPresentation/Example/SampleStatus.swift`.

Shape: `SampleHomeScreen` keeps its own models over `ExampleHome`, as `ExampleHomeScreen` does, and is placed in `SceneScreenContent.page` when there is no settled picture and no session. The real Home never mixes sample and
own values. All three days are built when it first appears, so a choice changes within 0.35 s. The classic builds keep `ExampleHomeScreen` and the old tour; `OnboardingFlow` takes one more fact, `startsOnSample`.
`HealthChoice` is additive; a tester who already has pictures sees no change.

Tests: `ExampleHomeTests` (three days, one coherent story each, no writes, figure levels set, the last head is the drawn level), `SampleStatusTests` (every case of `FirstPictureOutlook` and each chrome), `OnboardingModelTests`
(two pages; back from Health; the duplicate-steps page only when needed), `AppPreferences` coding with and without the new field, `NotificationConsent`. With `FakeHealthAccessPort` or the stub authoriser: "Look around first" makes **zero**
Health and zero notification requests, now and at the next launch; "Use my data" makes one and starts the backfill. UI: the first screen's three choices, look around, change the day, use my data, relaunch in each state; 375 x 667 in both languages;
the sample never appears in a stored snapshot or in the App Group.

Acceptance: a fresh install shows a painted, walking picture as its first screen; after "Look around first" no system sheet appears for the rest of that day; the two recordings of the same choices are identical except for the walk.

### 6.5 Lane E: the widget (3 to 4 days plus the phone)

Builds 3.8, and SceneEngine 3.15.0. One builder owns `Widget/DrawnFigure/DrawnFigureWidget.swift`. Also `Widget/DrawnFigure/DrawnFigureDiagnostic.swift`, `Widget/Intents/`, `Sources/WidgetCore/DrawnFigure*.swift`, `SceneWidgetEntry.swift`,
`SceneWidgetTimeline+DrawnFigure.swift`, `WidgetCoreConstants.swift`, `Sources/SceneRendering/SceneLayoutMetrics.swift`, `SceneDrawnLightView.swift`, `Sources/SceneEngine/SceneParameters.swift`, `SceneComposer.swift`,
`Sources/AppCore/Scene/SceneService.swift` and `SceneInputsBuilder.swift` (the cause), `App/Home/DrawnFigure.swift` (which Settings rows a build has), `tools/check-release-harness.sh`.

Order: (1) SceneEngine: the walking rule, the cause, no fade. Lane C reads the walking rule in `SceneHomePicture`. (2) The line and the sky's place. (3) The tap. (4) Clean stills. (5) The gallery. The first four go into the first Mac build.

Before building the tap, render the line on four slopes at three places on the road, in both sizes and both languages, with sun, cloud, rain and moon.

Tests: `DrawnFigurePlaysTests` (every posture, energy, session, age: a fine daytime state plays a clip that moves; the quiet states are listed by name), `WidgetFactsTests` (order, wrap, reset after 30 minutes and on a new day, budgets of 24 and 12, every
state in both languages, no fact without today's cause), timeline dates after a tap, broken stored JSON, the line's band against the highest head, the sky's piece inside the widget, a source check that the control does not contain the lanes,
`StoredNameGuardTests` (the new key; Delete All Data clears it), `BuildVariantGuardTests` (the tester line only in Internal). SceneEngine fingerprints for 3.15.0. `UITests/WidgetSimCheckTests.swift`: tap him, the line changes; tap again, another fact; tap the
far side, the app opens.

**On Roger's phone, 30 December:** both controls (Toggle and Button), twenty taps, twenty changed lines; ten quick taps without a black or blank widget; one hour on the Home Screen; a workday and a night of battery. Memory: the extension peaked at 57.7 MB of its 58 MB
budget in `docs/ui-screenshots/widget-sim-d1baa2ce/report.txt`, so every widget build states that number again.
Fallbacks, in order: Button instead of Toggle; words that change after the reload; the walking widget with its line and no tap.

**Second step (3.8.5)** goes in only if the first is clean on the phone by 3 January, Roger has seen the loop as a GIF and said yes, the fonts stay under 25,000,000 bytes and the memory under budget. The older man needs 109 lanes at 10 pictures a second and is refused
(the cap is 100); at 8 he needs 92 before any blinks are added.

### 6.6 Lane F: words, Details, pages, focus, feeling (3 days, merged last)

Builds 2, 3.6, 3.7 and the day's sentences. Owns the values of existing strings (6.0), `App/Home/ReadoutText.swift` (after A), `App/Notebook/Hub/NotebookHubToday.swift` (after A), `NotebookHubWeek.swift`, `NotebookHubSheet.swift` (title, after A),
`App/Home/Detail/EnergyDetailPage.swift`, `SlopeDetailPage.swift`, `RoadDetailPage.swift`, `FigureAgeDetailPage.swift`, `App/Home/HomeSummaryLine.swift`, `App/Focus/SessionEntry.swift`, `App/Screens/CheckInSheet.swift`, `App/Notebook/CheckInControls.swift`,
`Sources/AppPresentation/Readouts/StepsCurve.swift`, `FigureAgeReadout.swift` (the reason per day), `Sources/ActionEngine/ActionConstants+Copy.swift`, `Sources/WidgetCore/WidgetCopy.swift`, `Sources/SceneRendering/SceneVocabulary.swift` (figure words, feeling words).

Tests: a new catalogue test that fails when a retired word (2.4) returns under `home.`, `detail.`, `scene.`, `focus.` or `onboarding.start`, and when "age", "younger", "older", 年龄, 年轻 or 岁 stands in a figure key; `OnboardingCatalogTests` (it pins "resistance / 阻力" and forbids a sky
title), `ReadoutCatalogTests`, `UIStringCatalogTests`, `WidgetCopyTests` (the focus lines stay equal to the catalogue), `StepsCurve` (last point equals the total), `FigureAgeReadoutTests`, the action copy budgets, `CheckInTests`. Every new line passes `ForbiddenList`.
One Chinese reader who has not seen the app reads the Chinese before the freeze.

Acceptance: Home, Details, page and widget use the same word for the same reading on the same day (a table test over `SceneAnswer`, `ReadoutText` and `WidgetFacts`); one number for steps on the Steps page.

### 6.7 Lane G: launch (from 2 January)

- **The build strangers get.** External TestFlight of the Beta, if Roger says yes: `tools/testflight-upload.sh --external`. To Beta App Review by 3 January. Check the tester limits on Apple's own page.
- **Text that must tell the truth on the same day:** `docs/release/app-store-submission.md` sections 3, 4, 5 and 9, `README.md` lines 35 to 54, `docs/privacy-site/support.html` line 44, `docs/release/pilot-tester-guide.md`, `docs/field-validation.md`, notes in the EU launch
  research and the wording audit. "Hidden until you tap" and "with its likely range" become false the day lane A lands. Review notes stay under 4,000 bytes.
- **Shot list** (`docs/release/launch-shot-list.md`, new). 0 to 3 s: a finger taps the widget, the line changes. 3 to 12 s: "Rested", then "Worn out". 12 to 20 s: touch the sky, touch the hill. 20 to 26 s: body age, one large number. End card: "Needs an Apple Watch worn to sleep. Learns
  your usual over a few weeks." Captions that are true: "Worn out? The hill gets steep." / 累着了，坡就陡。 Not "Bad night, steep hill", not "My phone knows how I slept". "Sample day" stays visible whenever the numbers are not the speaker's. The spoken number is the speaker's own, unedited:
  "By our formula, my body age is N."
- **Dates.** 30 December: pictures shown to five strangers; first phone build. 2 January: go or no-go on 3.8.0. 3 January: build to Beta App Review; decision on the widget's second step. 5 or 6 January: the ten-second test on the phone, change words only. 7 January: full Mac round. 8 January:
  freeze. 12 to 14 January: film the exact public build.

### 6.8 If time runs out, cut in this order

The widget's second step. The "Put this on your Home Screen" card. The sentence on where the 25 minutes come from. Heads that answer a tap. The sky's and the hill's own response (keep the wash and the words). AgeEngine 3.8.0. The key row, replaced by one line of two links under the headline.
**Never cut:** body age open; the sample first screen; no unasked permission sheets; the walking widget; the widget's sentence.

---

## 7. Later: character animation, in order of value

After 15 January, or earlier only where marked. Each new drawing needs Roger's eye before it enters the code.

1. **Touch him on Home and he answers** (existing clips, no cost; the first thing if a builder is free after 3 January). The words come at once; then a walking grown-up or older man stops, stands, blinks and walks on, and a seated one gets up and sits down again. For: he is a person, not a loop. Limits: a stop waits for the walk's
   first frame, up to 1 s for the grown-up and 3 s for the older man, whose whole answer takes about 11 s, so it must be interruptible on a joined frame. Start with the seated grown-up. Built in `SceneFigureFrames` on `SceneFrameTransitions`.
2. **The grown-up tired:** a covered yawn, standing and seated. For: about half of all days he is the figure, and tired he looks exactly like rested.
3. **The older man tired:** a small yawn, and both hands on the cane with one long breath. For: the same, on about a quarter of days.
4. **A small answer for all three:** the head comes up and one slow look round, about 2 s, seated and standing. For: every touch, quicker than getting up.
5. **The child sits down, gets up and blinks.** For: he is the only one who still changes pose with a jump.
6. **Dozing in the seat at night,** one per age. For: a bedtime look that differs from the afternoon.
7. **After exercise,** hands on hips, breathing out, for the grown-up and the older man. For: the recovering state.
8. **He walks what you walked:** opening the app again, he goes from where you last saw him to where your steps put him. For: a reason to look twice. Needs a travel path without sliding feet.

Not planned: a wave, a cheer, a sad walk, looking at the viewer, any breathing loop.
Also later: the shorter strain alert that no longer lists alcohol and the menstrual cycle on the Lock Screen; re-centring the formula on at least 200 volunteers; moving the App Store build to the scene Home; the remaining strings in Settings, the paywall and notifications.

---

## 8. Conflicts settled here

| Question | Choice | Reason |
|---|---|---|
| Words for the hill | Recovery: Good, Normal, Low, Very low | three of four reviewers; one set of words |
| The figure's words | "you look old today", "like a kid" | no age word, no gender, cause first |
| Labels on the three choices | Rested, Usual, Worn out | true for hill, sky and figure together; "short night" is false for the hill |
| Usual's sky | clouds | then the three choices show all three skies |
| Second exit on the first screen | "Look around first" only | it says what happens; two exits did the same thing |
| Wellness line | Health page | everyone with real numbers passes it; the first screen is also the video's first shot |
| Widget at rest | one sentence, always | three testers got nothing from a wordless widget |
| First fact after a tap | the person | people who touch a person expect him to answer |
| Home answer: second tap | opens the page | people tap again for more |
| Sheet name | Details | shortest, chosen by most |
| Energy times | quarter hour, "about" | 2:39 claims too much |
| No fitness reading | no number, ask for walks | the number would be the real age |
| Engine's "on par" class | left alone, not shown | no contract change needed |
| Figure on the widget and on Home | one walking rule for both | they are filmed one after the other |
| Figure's fade | removed | it was the range, drawn |

---

## 9. For Roger

**Answered on 25 December 2026, about 11:14 Seattle: "三件事都按建议"** (all three as recommended). He had the pictures, a page to tap and three questions: the new formula (4 below), the focus
button "Focus 40 min" with a timer (3.10 (i)), and a public TestFlight link for at most 200 people (2 below). Yes to each. The words near the picture (1), the walking by day (3) and the names
(5) were in what he was shown; he asked for no change to them. The list as it was written before:

Send with before-and-after pictures in English (3.11), light and dark: Home with the three cells, the first screen, the widget with its line.

1. **Words back near the picture.** You removed the notes over the figure on 1 December. This puts three short labels in the white card at the foot and one sentence in the widget's sky, none over the figure. Recommendation: yes. If no: marks without words on Home, and the widget's sentence only for the first
   days.
2. **What strangers install.** The App Store build still draws the old Home and has no moving widget. Recommendation: a public TestFlight link to the Beta, sent for review by 3 January; the App Store build follows after the videos. Answer needed by 28 December.
3. **He keeps walking by day,** also while you sit, and sits only for a reason. The figure then no longer shows that you have been sitting. Recommendation: yes, on the widget and on Home.
4. **The new formula** (AgeEngine 3.8.0). The numbers spread from 1.8 to 2.9 years; four in ten still read within a year of their real age; a man of 25 may read older. Recommendation: yes. Table 3 of the paper is checked.
5. **The names,** once, for all: section 2.1, with "Notebook" becoming "Details" / 详细数据. Recommendation: yes.
