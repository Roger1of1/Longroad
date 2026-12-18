# Longroad Pilot: Tester Guide / 试用说明

Forward this page to pilot testers (plan: [plans/2026-11-03-testflight-pilot.md](../plans/2026-11-03-testflight-pilot.md)).
Chinese first, English below. Written on 3 November 2026; the section "这一版要看什么" / "What to look at in this build" was
added on 19 November 2026 (Seattle) for the Beta builds from 1980.2 on ([builds.md](builds.md)). Update that section with each
build that changes what testers see.

## 中文

谢谢你来试用 Longroad。它用你 Apple Watch 夜里的数据（心率、HRV、睡眠、手腕温度），每天早上告诉你身体恢复得怎么样，并预报今天
的精力。它是健康参考，不是医疗器械，不做诊断。

**安装**
1. 在 iPhone 上装 TestFlight（App Store 里免费）。
2. 点 Roger 发给你的链接，装上 Longroad。
3. 打开 App，按提示允许读取"健康"数据，也建议允许通知。

**每天要做的（很少）**
- 晚上尽量戴着 Apple Watch 睡觉。其他生活照常，不用为了试用改变什么。
- 早上看一眼首页。App 问你"现在精力怎么样"时，顺手点一下。
- 看到不对劲、看不懂、或者出错的地方：截个屏，用 TestFlight 的"发送反馈"写一句话。

**这一版要看什么（测试版 1980.2 起）**
- **首页是一整幅画。** 测试版的首页默认是一整幅画加几行标注。想换回原来的页面：设置 → 首页 → "原来的"。两种都可以试，告诉 Roger 你更喜欢哪个、为什么。
- **笔记本。** 画面上的"笔记本"按钮打开笔记本：心率、HRV、睡眠等每一项的详细页。看看找不找得到你想看的东西。
- **会动的桌面小组件（测试版才有）。** 加小组件：
  1. 在主屏幕空白处长按，直到图标晃动；点左上角"编辑"→"添加小组件"。
  2. 搜索 Longroad，选"山坡小人"。2026 年 12 月 18 日之后的测试版里，主屏幕上只有这一个：手绘的小人，会按你身体的状态换动作（走、停下伸懒腰、累了打哈欠、坐下、扶膝）。
  3. 选小号或中号，点"添加小组件"。
  - 以前加过"Longroad 手绘小人（原型）"：它就是现在的"山坡小人"，只是改了名字，不用动它。
  - 以前加过不会动的"山坡小人"（小号或中号），或者"Longroad 动画测试（MVP）"：更新后它会变成空白或者消失。长按它，点"移除小组件"，再按上面的步骤加一个新的。
  - 锁屏上的"山坡小人"照旧，不受影响。
- **请留意：** 小人动得顺不顺；有没有闪（一瞬间空白、两个小人叠在一起、突然跳到别的姿势）；是不是变成一块黑色。小人不动的时候，小组件顶上会有一行小字，说为什么不动。遇到问题，截一张图（有这行小字就带上），用 TestFlight 发反馈。
- **正常的情况，不是问题：** 打开了"减弱动态效果"（设置 → 辅助功能 → 动态效果）时小人不动；息屏常亮时小人不动。
- **耗电：** 用几天后，看一眼 设置 → 电池，Longroad 有没有排在前面。告诉 Roger 你看到的。

**每周回答 Roger 三个问题**
1. 这周收到过提醒吗？合理吗（生病、喝酒、没睡好，还是什么都没有）？
2. 早上的"坡度"（歇一歇 / 悠着点 / 稳着来 / 放开走）和你的感觉对得上吗：大多数天、有些天、很少？
3. 精力预报的"天气"和你这一天的状态对得上吗：大多数天、有些天、很少？

**第 2 周和最后，导出一次备份（要你先同意）**
- 设置 → 数据 → 加密导出备份。设一个口令。
- 把备份文件发给 Roger，口令用另一种方式单独发（比如一个发文件，一个发短信）。
- 备份里有你的健康记录。只有 Roger 和他电脑上的分析会读它。报告里只写次数和差别，不写你的具体数值。试用结束或你要求时会删除。随时可以退出。

**女性测试者（可选）**：如果你没有用激素避孕、在"健康"里记录月经、戴的是 Series 8 或更新的手表（或 Ultra），App 可以在后台试着
用手腕温度判断排卵日。这需要连续记录 3 个周期，所以会比试用期长一些。不想参加就忽略。

试用大约 4–6 周。有任何问题直接问 Roger。

## English

Thank you for trying Longroad. It reads your Apple Watch's overnight data (heart rate, HRV, sleep, wrist temperature) and tells
you each morning how recovered you are, with a forecast of your energy for the day. It is a wellness guide, not a medical device,
and it does not diagnose anything.

**Install**
1. Install TestFlight on your iPhone (free on the App Store).
2. Open the link Roger sends you and install Longroad.
3. Open the app, allow Health access when asked, and allow notifications if you can.

**Every day (very little)**
- Wear your Apple Watch to bed as often as you can. Otherwise live as usual.
- Glance at Home in the morning. When the app asks how your energy is, answer with a tap.
- Anything wrong, confusing or broken: take a screenshot and send a sentence with TestFlight's "Send Beta Feedback".

**What to look at in this build (Beta 1980.2 and later)**
- **Home is one picture.** In the test build, Home is a picture over the whole screen with a few notes on it. To go back to the
  classic page: Settings → Home → Classic. Try both and tell Roger which you prefer, and why.
- **The Notebook.** The "Notebook" button on the picture opens it: a detail page for each measure (heart rate, HRV, sleep and
  the others). See whether you can find what you want to look at.
- **The moving Home Screen widget (test builds only).** To add it:
  1. Touch and hold an empty spot of the Home Screen until the icons jiggle; tap Edit (top left) → Add Widget.
  2. Search for Longroad and choose "Hillside Walker". In test builds after 18 December 2026 it is the only one on the Home
     Screen: the drawn figure, which changes what it does with your body's state (walking, stopping to stretch, a tired yawn,
     sitting, hands on the knees).
  3. Pick small or medium and tap Add Widget.
  - If you added "Longroad — drawn figure (prototype)" before: it is today's "Hillside Walker" under a new name. Leave it.
  - If you added the still "Hillside Walker" (small or medium) or "Longroad — motion test (MVP)" before: it goes blank or
    disappears after the update. Touch and hold it, tap Remove Widget, and add a new one with the steps above.
  - The "Hillside Walker" on the Lock Screen is as before.
- **Please watch for:** whether the figure moves smoothly; any flicker (a blank moment, two figures on each other, a sudden jump
  to another pose); a black box instead of the picture. When the figure is still, a line of small text at the widget's top
  edge says why. When something is wrong, take a screenshot (with that line, if it shows) and send it with TestFlight's
  feedback.
- **Expected, not a fault:** the figure stays still with Reduce Motion on (Settings → Accessibility → Motion) and on the
  Always-On display.
- **Battery:** after a few days, look at Settings → Battery and tell Roger whether Longroad is near the top.

**Three questions for Roger, once a week**
1. Did you get any alert this week? Did it make sense (ill, drinking, short sleep, nothing)?
2. Did the morning slope (Recover, Care, Steady, Go) match how you felt: most days, some, few?
3. Did the energy forecast's sky match your day: most days, some, few?

**At week 2 and at the end, export a backup (only with your consent)**
- Settings → Data → Export encrypted backup, with a passphrase.
- Send the file to Roger, and the passphrase separately (for example the file by AirDrop, the passphrase by text).
- The backup holds your health records. Only Roger and the analysis on his Mac read it; reports keep counts and differences,
  never your values; it is deleted at the end of the pilot or whenever you ask; you can stop at any time.

**Women testers (optional):** if you use no hormonal contraception, log periods in Health and sleep with a Series 8 or later
Watch (or an Ultra), the app can try, in the background, to place ovulation from wrist temperature. It needs three logged
cycles, so it runs longer than the pilot. Ignore this if you'd rather not.

The pilot lasts about 4–6 weeks. Ask Roger anything.
