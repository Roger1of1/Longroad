# Longroad: Tester Guide

Forward this page to testers (plan: [plans/2026-11-03-testflight-pilot.md](../plans/2026-11-03-testflight-pilot.md)). English first, 中文在后面.

Written on 3 November 2026, rewritten on 25 December (UTC; the evening of 24 December in Seattle) and changed on 26 December 2026 for the Beta build whose Home
and widget show the picture alone (D-UI-30, D-UI-31). Send it with that build or a later one, never with an earlier one: those show other words and buttons. The builds are listed in
[builds.md](builds.md). Update "What to look at in this build" with each build that changes what testers see.

## English

Thank you for trying Longroad. It draws one picture of how your body is doing today, from what your Apple Watch records while you sleep. It is for general
wellness only. It is not a medical device.

**Please open the app before you read on.** What you understood without help is the most useful thing you can tell me: in one sentence, what did you think the
picture means?

**What you need**
- An iPhone with iOS 26 or later, and an Apple Watch that you wear to sleep.
- TestFlight, Apple's free app for test versions, from the App Store.

**Install**
1. Open the link I sent you and install Longroad.
2. The first screen is a sample day. Tap the road, the sky and the person: each opens a page that says what it means.
3. Tap "Use my data" and let Longroad read your data in Apple Health.
4. If last night is on record, your own picture comes the same day. If not, wear the watch tonight: it comes tomorrow. Until then you see the sample, with
   "Sample day" at the top.

**Every day (very little)**
- Wear the watch to sleep as often as you can. Otherwise live as usual.
- Look at the picture in the morning. In Longroad, tap the road, the sky or the person when you want to know why.
- When you feel like it, tap the pencil under the picture and touch one of the five faces. The page Energy asks for your energy too, and that helps the app
  learn it.
- Something wrong, confusing or ugly: take a screenshot and send it with a sentence through TestFlight.

**What the picture says**
- **The hill is your recovery over the last 7 nights.** Good is downhill, normal is flat, low is a climb.
- **The sky is your energy now,** an estimate from your sleep and the time of day. It is not the weather outside.
- **The person is you after last night.** A better night than your usual draws a kid, a rougher one an old person.
- They cover different times, so they can disagree. A short night and high energy this morning can both be true.
- For about the first four weeks the hill may be a dashed line, and the page Recovery says "Still learning what's normal for you". Nights your watch
  recorded in the last 90 days count.

**What to look at in this build**
- **Home is only the picture.** The road, the sky (its sun, cloud or rain) and the person each open a page. Do you understand it at first glance? Is there one
  you don't believe?
- **Details** (the small page at the upper right, or swipe up): the day in one sentence, every reading with a page behind it, the focus timer and the way to
  Settings. Can you find what you look for?
- **Body age:** one number, updated weekly, from our own formula. It needs a week of nights and a cardio fitness reading. If the page asks for one, take a few
  brisk outdoor walks with the watch.
- **The moving widget.** The person lives on your Home Screen. To add it:
  1. Touch and hold an empty spot of the Home Screen until the icons jiggle. Tap Edit, then Add Widget.
  2. Search for Longroad and choose Hillside Walker, small or medium.
  3. Tap the person. Three pencil strokes should come at once, and a moment later the person does something. How many seconds does it take?
  4. Tap a few times in a row, and look again in the evening and at night. A tap beside the person opens the app.
  - A Longroad widget from an old test build may be blank now. Remove it and add this one.

**Please watch for**
- The person on the widget: any flicker, a blank moment, the person drawn twice, a sudden jump to another pose, a black box, a tap without an answer.
- Words that are cut off, or two places that say different things about the same day.
- After a few days, look at Settings > Battery. Is Longroad near the top?

**Expected, not a fault**
- The widget has no words. They are in the app, behind a touch.
- With Reduce Motion on (Settings > Accessibility > Motion) the person stands still, and a tap opens the app. On the Always-On display the person stands still too.
- On the widget the person walks by day while you sit, sits down at 8 PM and sleeps at night; a kid stays up. That is part of the picture; it doesn't say what
  you are doing.
- Longroad asks for notifications only in a focus session, when you want a reminder to get up. If you want its rare alerts too, allow them in Longroad's Settings, under
  Notifications.

**Three questions, once a week**
1. Did an alert come this week? Did it make sense (ill, drinking, short sleep, nothing)?
2. Did the hill (your recovery: good, normal, low, very low) match how the week felt: most days, some, few?
3. Did the sky (your energy: high, medium, low) match your day: most days, some, few?

**What I can see**
- The app sends nothing. TestFlight, which is Apple's, shows me your iPhone model and iOS version, when you installed the app and how often you open it, crash reports, and the feedback you send with your screenshots.
  Look at a screenshot before you send it: it shows your readings.

**At week 2 and at the end, a backup (only if you agree)**
- Longroad's Settings > Your data > Export encrypted backup. Choose a passphrase.
- Send me the file, and the passphrase by another way (for example the file by AirDrop, the passphrase by text).
- The backup holds your health records. Only I read it, with an analysis on my own Mac. Reports keep counts and differences, never your values. I delete it at
  the end of the test or when you ask. You can stop at any time.

**Women testers (optional):** if you use no hormonal contraception, log periods in Health and sleep with a Series 8 or later Watch (or an Ultra), the app can
try, in the background, to place ovulation from wrist temperature. It needs three logged cycles, so it runs longer than the test. Ignore this if you'd rather
not.

The test lasts about 4 to 6 weeks. A test build works for up to 90 days; TestFlight brings the next one. Ask me anything.

## 中文

谢谢你来试用 Longroad。它用 Apple Watch 夜里记下的数据，每天画一幅画，看懂你今天的身体。仅供健康参考，不是医疗器械。

**先打开 app，再往下看。** 用一句话告诉我：没看说明的时候，你觉得这幅画在说什么？这对我最有用。

**需要什么：** iPhone（iOS 26 或更新）、睡觉时戴的 Apple Watch，还有 App Store 里免费的 TestFlight。

**安装**
1. 点我发的链接，装上 Longroad。
2. 第一屏是示例。点一点路、天空和小人，每个都会打开一页，说明它是什么意思。
3. 点「用我的数据」，允许 Longroad 读取「健康」里的数据。
4. 昨晚有记录，今天就有你自己的画；没有的话，今晚戴着表睡，明早就有。在那之前看到的是示例。

**每天（很少）**
- 尽量戴着手表睡觉，其他照常。
- 早上看一眼；想知道为什么，就在 app 里点一下路、天空或小人。
- 想起来就点一下画下面的铅笔，选一张脸（「感觉怎样？」）。
- 哪里不对、看不懂、不好看：截个屏，写一句话，用 TestFlight 发给我。

**画里说什么**
- 山坡是最近 7 晚的恢复：好是下坡，正常是平路，偏低是上坡。
- 天空是现在的精力，不是外面的天气。
- 小人是昨晚之后的你：比平常歇得好画成小孩，歇得差画成老人。
- 三样说的是不同的时间，所以可能不一致。
- 头四周左右，山坡可能是虚线：还在了解你平常什么样。

**这一版重点看**
- 首页只有一幅画。点路、天空（太阳、云或雨）和小人：打开的那一页，一眼看得懂吗？有没有你不信的？
- 「详细数据」（点右上角那张小纸，或往上划）里，找不找得到你想看的？
- 身体年龄：要戴着表睡一周，还要有心肺适能读数；没有的话，戴着表在户外快走几次。
- 会动的小组件：长按主屏幕空白处 → 编辑 → 添加小组件 → 搜 Longroad → 选「山坡小人」。点点小人：头上马上出现三道铅笔线，过一会儿他会动一下。要等几秒？连着多点几下，晚上和夜里也看看他。点他旁边，打开 app。

**请留意：** 小人有没有闪、空白、叠影、突然跳动、变成黑块，或者点了没反应；字有没有被截断；用几天后看看电池里 Longroad 排第几。

**不是问题：** 小组件上没有字；打开「减弱动态效果」或息屏常亮时，小人不动；你坐着，小人白天也在走，晚上八点坐下，夜里睡觉（画成小孩时不睡），那只是画。

**每周三个问题**
1. 收到过提醒吗？合理吗？
2. 山坡（恢复）和你这一周的感觉对得上吗：大多数天、有些天、很少？
3. 天空（精力）和你这一天对得上吗：大多数天、有些天、很少？

**我能看到什么：** app 不发送任何东西。Apple 的 TestFlight 会给我看你的 iPhone 型号和 iOS 版本、安装日期、打开次数、崩溃报告和你发的反馈。截图里有你的读数，发之前看一眼。

**第 2 周和最后，一份备份（你同意才做）：** Longroad 的设置 → 你的数据 → 加密导出备份，设一个口令；文件和口令分开发给我。里面有你的健康记录，只有我和
我电脑上的分析会读；报告只写次数和差别，不写你的数值；试用结束或你要求时就删。随时可以退出。

试用大约 4 到 6 周。有问题直接问我。
