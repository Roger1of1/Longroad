Roger 2026-10-09 对交接说明第 3 节 12 个未决问题的回答（实施依据）：
1. 专注开始：只留首页「Start focus」按钮（按此刻状态选类型，同组件按钮：识别为运动或 HealthKit 有进行中锻炼 → 运动，否则读书）；删除单击画面开读书与双击开运动（保持极简、减少手动操作）。会话中按钮原地变「End focus」。
2. 专注计时不出数字：读书横线随时间填满一页、走动段挪「今天的路」标记、进度只用词（Just started / Halfway through / Almost done）；修订 D-UI-9「计时用 Reddit Mono」那一句。
3. 五个评分小人统一用于专注结束自评、分段自评、打卡、Live Activity；先用样稿脚本生成的小人，画师人设出来后只换资产。
4. 首页身体年龄默认隐藏（斜线遮、Tap to show）；设置里两个开关不变（关闭身体年龄 bodyAgeOptOut；首页显示 / 隐藏年龄行 hidesAgeLine）；详情页区间只写数值（35–39），不写「About 2 yrs either way」；去掉「点小人看年龄行」手势。
5. 锈红 #9A3A2A 只用于「删除全部数据」，写进令牌；深色另配同色相、对比度够的值。
6. 锁定卡「解锁」先开付费墙（R-P6-8 单一购买路径）；锁定时首页只画线稿，不画上次场景（R-P5-B6）。
7. 「Sign in with WHOOP」用本系统墨色按钮，不放 WHOOP 标志；来自 WHOOP 的读数在详情页标一行「Data by WHOOP」（WHOOP 品牌规范：数据要标来源）。
8. 引导页码不带总数。
9. 坡度英文说法改用 resistance（现有英文文案里说坡度的 effort 全改，如 onboarding.tour.slope.title「The Slope Is Today's Effort」）。
10. 身体年龄校准期：给「最可能的预测」，不留空白——显示 AgeEngine 每周已算的中心值 delta 与区间 interval（BaselineAgeEstimate 在校准期也有，只是 displayedDelta = nil），标「Early estimate」、置信刻痕一道；详情页列出四道校准门（打分夜 ≥ 21；SRI ≥ 4 个有效周；VO2 近 8 周 ≥ 1 条且累计 ≥ 3 条；步速近 8 周 ≥ 4 周有样本；后两门 56 天豁免）满足了几道。修订规格 6.4 / 第 14 节「校准中不显示年龄」。小人照旧线稿。
11. 回填历史：一句定性话 + 一条随回填填满的细横线（同专注计时的形状），不出数字；进度取回填现有进度记录。
12. 深色版「Start focus」用描边。
