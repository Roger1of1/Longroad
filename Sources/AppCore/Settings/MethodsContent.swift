import Foundation
import VitalsCore

/// 方法页正文（规格 10.6「方法页与免责」、第 16 节「证据薄弱或无法核实的点，以及产品里的诚实处理」；阶段 3 计划 Task 15）。
///
/// 静态内容，英文与简体中文两种语言（阶段 5 copy-en）：英文逐段对照中文，只说实现里有的东西，引同一组文献。ARL、后验概率、
/// 置信序列等统计术语只在这一页出现（规格 10.6）。数值与各常量表同源（`AgeParameters`、`SceneConstants`、`FocusConstants`、
/// `EngineParameters`），改常量时两种语言同步改这里——方法页是对外的那份说明，不能与实现各说各话。
/// 健康框架（裁定 R-P5-A7）：不提病症名、不下判断；免责句是唯一可以出现「医疗」的地方。英文把「急性」称作 short-term
///（acute 在英文里是临床用语）。放在 AppCore 而不是 app 的资源文件：主题齐全、两种语言段数一致、禁用词与免责句由测试核对
///（`MethodsContentTests`）。
public enum MethodsContent {

    /// 页头的题记（裁定 R-P6-33）：产品名 Longroad 的来处——健康是一条长路，屈原《离骚》的这一句。只是题记、不是方法正文，
    /// 不带数字；中文用原句，英文是意译。
    public static let epigraph = LocalizedCopy(
        en: "The road ahead is long and winding; I will keep searching, high and low.",
        zhHans: "路漫漫其修远兮，吾将上下而求索"
    )
    /// 题记的出处（两种语言各按自己的破折号写法）。
    public static let epigraphSource = LocalizedCopy(en: "— Qu Yuan, Li Sao", zhHans: "——屈原《离骚》")

    /// 免责（规格 10.6：首启页与方法页底部各一次）。
    public static let disclaimer = LocalizedCopy(
        en: "For general wellness only. Not a medical device. Talk with your doctor about medical decisions.",
        zhHans: "仅供健康参考，非医疗器械；医疗决定请咨询医生。"
    )

    public static let sections: [MethodsSection] = [
        // The two opening sections and the chapter names (`methods.chapter.*`) say what Home, its pages and Details say since D-UI-25: the
        // hill is your recovery, the sky your energy, the person you.
        MethodsSection(topic: .readingTheScene, title: LocalizedCopy(en: "How to read the picture", zhHans: "画面怎么读"), paragraphs: [
            LocalizedCopy(
                en: "Home is one picture of how your body is doing today: a hill, a sky and a person. The hill is your recovery. Downhill means you've recovered well and can push, a flat road is an ordinary day, and the steeper it gets, the more you'll want to take it easy. It compares your last 7 nights with what's normal for you, is set once each morning and stays the same all day. It only changes after a clear, lasting shift.",
                zhHans: "首页是一幅画，画的是你的身体今天怎么样：一道坡、一片天空、一个人。坡是你的恢复：下坡说明恢复得好、可以冲一冲，平路是平常的一天，越陡越该轻松点。它拿你最近 7 晚和你自己的平常比，每天早上定一次，当天不变；只有明显而持续的变化才会改。"
            ),
            LocalizedCopy(
                en: "Where the person stands on the road is how far you've come today. Your steps move them along, and after a night under 6 hours they start a little further back. The dashed line on the Steps page shows roughly where today's pace leads by bedtime.",
                zhHans: "小人在路上的位置，是你今天走到哪了：步数推着往前走；前一晚睡不到 6 小时，起点就往后挪一点。照今天的节奏，睡前大约能走到多少步，看「步数」页上的虚线。"
            ),
            LocalizedCopy(
                en: "The sky is your energy over the next one to three hours: a clear sky is high energy, clouds are medium, rain is low. It isn't the real weather, and it isn't about tomorrow.",
                zhHans: "天空是你接下来一到三小时的精力：天晴是充足，多云是一般，下雨是偏低。它不是真实天气，也不是明天。"
            ),
            LocalizedCopy(
                en: "The person is you, and shows three things. Age: a kid, a grown-up or an old person, today against your own recent days (see the next section). Energy: how much you have right now, from your latest answer to “How do you feel?” for up to three hours, otherwise from the same estimate as the sky; on a day your recovery is very low it stays at medium at most. Posture: what you're doing right now. The hill doesn't follow your energy: it moves over days, not hours.",
                zhHans: "小人就是你，带着三样东西。年龄：小孩、大人或老人，是今天和你自己最近的日子比（见下一节）。精力：你此刻有多少精力，最近一次「感觉怎样？」的回答最多管三小时，没有回答时和天空是同一个估计；恢复很低的那天，最多按一般来画。姿态：你此刻在做什么。坡不跟着精力变：它按天变，不按小时变。"
            ),
            LocalizedCopy(
                en: "When the road is dashed or the picture is an unfinished sketch, data is missing or the app is still learning what's normal for you. The app never passes off old values as today's.",
                zhHans: "路画成虚线、或者画面像没描完的线稿，说明数据不全，或者还在了解你的平常：app 绝不用旧值冒充今天的值。"
            ),
        ]),
        MethodsSection(topic: .figureAge, title: LocalizedCopy(en: "How old you look each morning", zhHans: "每天早上，画里的你几岁"), paragraphs: [
            LocalizedCopy(
                en: "Each morning, once last night is in, you're drawn as a kid, a grown-up or an old person. It reads three things you already have: your heart while you slept (sleeping heart rate, overnight HRV where your watch records it, and breathing when it runs above usual), last night's sleep (how long, and a later bedtime than usual), and yesterday's steps. Each is compared only with what's normal for you, never with your birthday, your body age or other people.",
                zhHans: "每天早上，昨晚的数据进来之后，你会被画成小孩、大人或老人。它读你已经有的三样东西：睡着时的心跳（睡眠心率、手表记录时的夜间 HRV、比平常高时的呼吸）、昨晚的睡眠（睡了多久、是不是比平常睡得晚）和昨天的步数。每一样只和你自己的平常比，不看生日、不看身体年龄，也不和别人比。"
            ),
            LocalizedCopy(
                en: "Your best quarter of recent days is a kid's day, the hardest quarter an old person's day, and the rest a grown-up's day, ranked against your own days of the last eight weeks. For your first three weeks a fixed line stands in until there are enough of your own days. Nights that point to extra strain, or a day you mark as feeling unwell, make an old person's day; traveling makes a grown-up's day, because those nights aren't compared. The age is set once each morning and stays the same all day, and it is a picture of your days, not a measurement.",
                zhHans: "你最近日子里最好的四分之一画成小孩，最吃力的四分之一画成老人，其余画成大人，都和你自己最近八周的日子排。头三周你自己的日子还不够，先用一条固定的线。几晚显示身体负荷偏大、或你标了身体不适的那天，画成老人；出行的日子画成大人，因为那几晚不作比较。年龄每天早上定一次，当天不变；它是你这些日子的一幅画，不是测量。"
            ),
            LocalizedCopy(
                en: "If you have a menstrual cycle, recording it in the Health app makes this fairer: heart rate runs a little higher in the second half of the cycle, and the app can only allow for that when it knows the phase.",
                zhHans: "如果你有月经周期，在健康 app 里记录它会让比较更公平：周期后半段心率会略高一些，app 只有知道处在哪个阶段时才能把它算进去。"
            ),
        ]),
        MethodsSection(topic: .dataSources, title: LocalizedCopy(en: "Where the numbers come from", zhHans: "数字从哪来"), paragraphs: [
            LocalizedCopy(
                en: "WHOOP: daily recovery (overnight HRV, sleeping resting heart rate, respiratory rate, skin temperature), sleep, and cycle records, pulled to this iPhone through WHOOP's official API.",
                zhHans: "WHOOP：每天的恢复（夜间 HRV、睡眠静息心率、呼吸率、皮温）、睡眠与周期记录，经 WHOOP 官方 API 拉到这台手机。"
            ),
            LocalizedCopy(
                en: "Apple Health (mostly from Apple Watch): daytime heart rate, steps, stand time, walking speed, VO₂ max estimates, and workouts, plus your date of birth and sex.",
                zhHans: "Apple 健康（以 Apple Watch 为主）：白天的心率、步数、站立、步速、VO₂ max 估计与锻炼记录，以及生日与性别。"
            ),
            LocalizedCopy(
                en: "Every calculation happens on this iPhone, and no data is uploaded to any server. The app's storage is excluded from iCloud Backup; the only way to back it up is the encrypted export in Settings.",
                zhHans: "全部计算在这台手机上完成，数据不上传任何服务器；存储文件排除在 iCloud 备份之外，唯一的备份路径是设置页的加密导出。"
            ),
            LocalizedCopy(
                en: "Body age is a \"risk-equivalent age\": each measure's hazard ratio (HR) for all-cause mortality is turned into how many years older or younger it is equivalent to, Δ = Σ r·c·ln(HR) / b. The app shows one whole number beside your real age. How it's put together is under How body age is figured.",
                zhHans: "身体年龄用「风险等效年龄」：把每个指标对全因死亡的风险比（HR）换算成「相当于年龄大或小几岁」，Δ = Σ r·c·ln(HR) / b。app 只给一个整数，旁边是你的实际年龄。怎么合起来的，见「身体年龄怎么算」。"
            ),
            LocalizedCopy(
                en: "There's also an internal quantity, the \"microlife\" (1 microlife = 30 minutes of life expectancy; Spiegelhalter 2012): last night's sleep and today's steps converted into a daily difference. It sets where the person stands on the road; neither the word nor its value ever appears on the picture.",
                zhHans: "另有一个只在内部用的量「微生命」（1 微生命 = 30 分钟预期寿命，Spiegelhalter 2012）：昨夜睡眠与今天步数折算的日均差额，决定小人在路上的位置，画面上不出现这个词和它的数值。"
            ),
        ]),
        // 身体年龄怎么算（Field Notebook 例外 E7、A10；样稿 § 10）：先用平常话，再给数——每个信号值几岁、公式；then when there is a number
        // (AgeEngine 3.7.1): the first one, the regular one, and none without cardio fitness; how long a fitness reading counts; and that the
        // formula changed with 3.8.0.
        // 门槛与 `AgeParameters.Display.CalibrationExit` 同源（`MethodsContentTests.bodyAgeSectionFollowsTheEngine` 核对）。
        MethodsSection(topic: .howBodyAgeIsFigured, title: LocalizedCopy(en: "How body age is figured", zhHans: "身体年龄怎么算"), paragraphs: [
            LocalizedCopy(
                en: "Body age compares your fitness and sleep habits with typical people your age and sex. It doesn't predict how long you will live.",
                zhHans: "身体年龄是把你的体能和睡眠习惯，跟同龄同性别的典型人群比较。它不预测寿命。"
            ),
            LocalizedCopy(
                en: "Four slow signals go into it: cardio fitness (VO₂ max), sleeping heart rate, sleep regularity and, from age 50, walking speed. Better than typical counts as younger, worse as older.",
                zhHans: "算进去的是四个变化慢的信号：心肺适能（VO₂ max）、睡眠心率、睡眠规律性，以及 50 岁起的步速。比典型好算年轻，比典型差算年老。"
            ),
            LocalizedCopy(
                en: "What two signals share is counted once, and each reading counts a little less than in the studies, because a watch isn't a laboratory. The total never goes past 10 years either way, and an adult's body age never goes below 18. It updates once a week, on Mondays.",
                zhHans: "两个信号重叠的部分只算一次；每个读数比研究里少算一点，因为手表不是实验室。总和无论哪个方向都不超过 10 岁，成年人的身体年龄不低于 18 岁。每周一更新一次。"
            ),
            LocalizedCopy(
                en: "Before those two discounts, what each signal is worth is its hazard ratio (HR) for all-cause mortality, turned into years with b = 0.09 per year: cardio fitness about −1.5 years per +1 MET of VO₂ max (HR 0.87); sleeping heart rate about +1.3 years per +10 bpm (HR 1.12); walking speed about −1.4 years per +0.1 m/s (HR 0.88). Sleep regularity follows a curve from Windred 2024 rather than a fixed step per point (see Where each coefficient comes from).",
                zhHans: "打这两道折之前，每个信号的分量是它对全因死亡的风险比（HR），按 b = 0.09 / 年换成年数：心肺适能每 +1 MET 的 VO₂ max 约 −1.5 岁（HR 0.87）；睡眠心率每 +10 bpm 约 +1.3 岁（HR 1.12）；步速每 +0.1 m/s 约 −1.4 岁（HR 0.88）。睡眠规律性按 Windred 2024 的曲线，不是每一分固定多少（见「每个系数的文献」）。"
            ),
            LocalizedCopy(
                en: "Put together, Δ = Σ r·c·ln(HR) / b, capped at ±10 years: r is what's left of a signal after its overlap with the others, and c is how well a watch reading stands for the true value. After both, cardio fitness moves body age about 1.1 years per MET, sleeping heart rate about 0.85 years per 10 bpm, and sleep regularity somewhere between −0.5 and +2.2 years.",
                zhHans: "合起来是 Δ = Σ r·c·ln(HR) / b，截断在 ±10 岁：r 是扣掉和其他信号的重叠之后剩下的部分，c 是手表读数能多大程度代表真实值。两样都算上之后，心肺适能每 1 MET 约动 1.1 岁，睡眠心率每 10 bpm 约动 0.85 岁，睡眠规律性在 −0.5 到 +2.2 岁之间。"
            ),
            LocalizedCopy(
                en: "The first number needs a week of sleep and your cardio fitness: 7 scored nights, and a VO₂ max estimate from the last 90 days. It comes on the day both are there, marked \"Early\", and can still move by about a year. It's a regular reading from 21 scored nights, 4 valid weeks of sleep regularity, and 3 VO₂ max estimates, at least 1 of them in the last 8 weeks; from age 50 it also waits for walking speed samples in at least 4 of the last 8 weeks.",
                zhHans: "第一个数字要一周的睡眠和你的心肺适能：7 个打分夜，加上近 90 天里的一条 VO₂ max 估计。两样都有的那天就出数，标「初步」，之后还可能变动 1 岁左右。满 21 个打分夜、4 个有效周的睡眠规律性、3 条 VO₂ max 估计（近 8 周里至少 1 条）之后是正式值；50 岁起还要等步速近 8 周里至少 4 周有样本。"
            ),
            LocalizedCopy(
                en: "Without cardio fitness there is no number, for someone who had one too: without it most people would read close to their real age, however fit they are. The next VO₂ max estimate brings it back. If there's still no walking speed sample 8 weeks after the first scored day, body age stops waiting for it and leaves it out. A regular reading doesn't go back to \"Early\".",
                zhHans: "没有心肺适能就没有数字，出过数字的人也一样：少了它，不管体能好不好，多数人读出来都和实际年龄差不多。下一条 VO₂ max 估计来了，数字就回来。首个打分日起满 8 周仍没有步速样本的，不再等它，也不计入。出过正式值之后，不会再退回「初步」。"
            ),
            LocalizedCopy(
                en: "Cardio fitness is the average of your VO₂ max estimates from the last 60 days. When there are none, the latest one from the last 90 days counts in full, so a few weeks without an outdoor walk don't pull your body age back to your real age.",
                zhHans: "心肺适能取最近 60 天 VO₂ max 估计的平均。60 天里一条都没有，就按最近 90 天里最新的一条全算，所以几周没在户外走路，身体年龄不会因此退回实际年龄。"
            ),
            LocalizedCopy(
                en: "In the first weeks your sleeping heart rate is the plain average of your nights. After about three weeks it's the trend the rest of the app uses.",
                zhHans: "头几周的睡眠心率取这些夜的平均；大约三周后，改用 app 其他地方也在用的趋势。"
            ),
            LocalizedCopy(
                en: "The formula changed with age engine 3.8.0: cardio fitness is compared with people in the United States (FRIEND) instead of fitter Norwegians (HUNT, Loe 2013), less is taken off each signal, and the total no longer shrinks with age. If your number moved then, the formula changed, not your body. The chart leaves out the weeks before.",
                zhHans: "算法在年龄引擎 3.8.0 换了：心肺适能改和美国人比（FRIEND），不再和体能更好的挪威人比（HUNT，Loe 2013）；每个信号少扣一些；总和不再随年龄收缩。如果你的数字那时动了，变的是算法，不是你的身体。图里不画那之前的几周。"
            ),
        ]),
        MethodsSection(topic: .coefficients, title: LocalizedCopy(en: "Where each coefficient comes from", zhHans: "每个系数的文献"), paragraphs: [
            LocalizedCopy(
                en: "Gompertz slope b = 0.09 per year: adult mortality rises about 8–10% per year, so a hazard difference of about 9% ≈ 1 year (sensitivity range 8.5–10%). Spiegelhalter and WHOOP use 0.10, PhenoAge uses 0.0917, and historical Gompertz fits give about 0.08; this app takes the middle value.",
                zhHans: "Gompertz 斜率 b = 0.09 / 年：成人死亡率每年上升约 8–10%，所以约 9% 的风险差 ≈ 1 岁（敏感性范围 8.5–10%）。Spiegelhalter 与 WHOOP 取 0.10，PhenoAge 取 0.0917，历史 Gompertz 拟合约 0.08，这里取中值。"
            ),
            LocalizedCopy(
                en: "The factor c is our own judgment, not a measured quantity. It says how well a watch reading stands for the true value: 0.8 for cardio fitness, which the watch estimates from outdoor walks and runs; 0.9 for sleeping heart rate, which it measures; 0.8 for sleep regularity, which is worked out from when you fell asleep and woke up.",
                zhHans: "系数 c 是我们自己的判断，不是测出来的量。它说的是手表读数能多大程度代表真实值：心肺适能 0.8，因为那是手表从户外走路和跑步估出来的；睡眠心率 0.9，因为那是直接测的；睡眠规律性 0.8，因为那是从入睡和醒来的时间算出来的。"
            ),
            LocalizedCopy(
                en: "VO₂ max: each +1 MET carries an all-cause mortality HR of 0.87 (95% confidence interval 0.84–0.90), from the Kodama 2009 meta-analysis; about −1.5 years per MET; c = 0.8.",
                zhHans: "VO₂ max：每 +1 MET 全因死亡 HR 0.87（95% 置信区间 0.84–0.90），Kodama 2009 荟萃分析；约 −1.5 岁 / MET；c = 0.8。"
            ),
            LocalizedCopy(
                en: "Sleeping resting heart rate: each +10 bpm carries HR 1.12, the geometric middle of Zhang 2016 (all-cause, 1.09) and Johansen 2013 (nighttime heart rate, 1.17); about +1.3 years; c = 0.9. Note that this is measured as nighttime heart rate.",
                zhHans: "睡眠静息心率：每 +10 bpm HR 1.12，取 Zhang 2016 全因 1.09 与 Johansen 2013 夜间心率 1.17 的几何中值；约 +1.3 岁；c = 0.9。注意是「夜间心率」口径。"
            ),
            LocalizedCopy(
                en: "Sleep regularity (SRI): since age engine 3.4.0 it follows the quintile results of Windred 2024 (UK Biobank) as a curve rather than a straight line. Against the least regular fifth (median SRI 65.1), HR is 0.80 at 75.6, 0.75 at 81.0, 0.72 at 85.2 and 0.70 at 89.8, flat below and above those points; c = 0.8. This comes from a single cohort with an average age of 62.",
                zhHans: "睡眠规律性 SRI：年龄引擎 3.4.0 起按 Windred 2024（UK Biobank）的五分位结果连成一条曲线，不再线性化。相对最不规律的五分之一（SRI 中位 65.1），SRI 75.6 时 HR 0.80、81.0 时 0.75、85.2 时 0.72、89.8 时 0.70，两端之外持平；c = 0.8。单一队列、平均 62 岁人群。"
            ),
            LocalizedCopy(
                en: "Walking speed: each +0.1 m/s carries HR 0.88 (Studenski 2011, pooled from nine cohorts, gait speed measured at study visits in adults 65 and older); about −1.4 years. Those are older people, so walking speed has a factor by age in the place of c: 0 under 50, where it is only tracked as a trend, 0.3 from 50 to 64, and 0.5 from 65 on.",
                zhHans: "步速：每 +0.1 m/s HR 0.88（Studenski 2011，九队列汇总，≥65 岁人群在研究随访时测的步速）；约 −1.4 岁。那是年纪大的人，所以步速不用 c，用按年龄的系数：50 岁以下是 0（只看趋势），50–64 岁 0.3，65 岁及以上 0.5。"
            ),
            LocalizedCopy(
                en: "Behavior items that feed microlives but not age: steps (smoothed from the Paluch 2022 quartile HRs) and sleep duration (under 6 hours HR 1.27, halved to allow for reverse causation; long sleep isn't penalized). The total offset is hard-capped at ±10 years.",
                zhHans: "只进微生命、不进年龄的行为项：步数（Paluch 2022 四分位 HR 平滑）、睡眠时长（不足 6 小时 HR 1.27，按反向因果打五折；长睡不惩罚）。总偏移硬截断 ±10 岁。"
            ),
        ]),
        MethodsSection(
            topic: .retentionAndOverlap, title: LocalizedCopy(en: "Retention ratios and overlapping measures", zhHans: "保留比与指标重叠"),
            paragraphs: [
                LocalizedCopy(
                    en: "These measures are related: people with good cardiorespiratory fitness tend to have a lower resting heart rate. Simply adding them would count the same health several times. So each item is multiplied by a retention ratio r: VO₂ max 0.90 (0.85–1.0), sleeping resting heart rate 0.75 (0.65–1.0), SRI 0.85 (0.80–0.90), walking speed 0.55 (0.50–0.70).",
                    zhHans: "这些指标彼此相关：心肺适能好的人静息心率往往也低。直接相加会把同一份健康算好几遍。所以每项乘一个保留比 r：VO₂ max 0.90（0.85–1.0）、睡眠静息心率 0.75（0.65–1.0）、SRI 0.85（0.80–0.90）、步速 0.55（0.50–0.70）。"
                ),
                LocalizedCopy(
                    en: "The basis is cohorts that adjusted for one another: resting heart rate keeps 55–100% of its effect after adding cardiorespiratory fitness (Cooper Center, Copenhagen Male Study, Belgian Fitness Study); sleep regularity is nearly independent of sleep duration and physical activity (Windred 2024 keeps 83% after adjusting for duration); walking speed correlates about −0.5 with peak VO₂ and is not significant after adjusting for physical activity.",
                    zhHans: "依据是互相调整过的队列：静息心率加入心肺适能后保留 55–100%（Cooper Center、Copenhagen Male Study、Belgian Fitness Study）；睡眠规律性与时长、体力活动几乎独立（Windred 2024 调整时长后保留 83%）；步速与 VO₂ 峰值相关约 −0.5，调整体力活动后不显著。"
                ),
                LocalizedCopy(
                    en: "To be honest: the retention ratios are an inference stitched together across cohorts. No published cohort includes all four measures adjusted for one another; their uncertainty (about ±15%) is the same order as the spread in b, and both go into the range.",
                    zhHans: "诚实地说：保留比是跨队列拼接的推断。没有任何已发表队列同时纳入这四项并互相调整；它的不确定（约 ±15%）与 b 的取值差同一量级，两者一起进区间。"
                ),
                LocalizedCopy(
                    en: "How overlapping items enter the range (since age engine 3.2.0): each r takes its endpoint according to the sign of that item's contribution. For the lower end every item goes toward \"younger\"; for the upper end every item goes toward \"older\"; the four r values aren't assumed to rise and fall together. When items point in different directions the range is wider as a result; when they point the same way it matches the earlier method.",
                    zhHans: "区间里重叠项怎么取（年龄引擎 3.2.0 起）：每个 r 按它那一项贡献的正负号各自取端点——求区间下端时让每一项都往「更年轻」那头取，求上端时都往「更老」那头取，不假设四个 r 同涨同跌。几项贡献方向不同时区间因此更宽，方向相同时与旧算法相同。"
                ),
                LocalizedCopy(
                    en: "There's also a consistency check that runs only in testing: it converts each item's marginal effect into a joint effect with the population correlation matrix (R⁻¹·β) for comparison. A plain matrix inversion flips the sign of resting heart rate, which contradicts the evidence, so it isn't used as the main method.",
                    zhHans: "另有一道只在测试里跑的一致性检查：用人群相关矩阵把各项的边际效应换算成联合效应（R⁻¹·β）作对照；纯矩阵求逆会让静息心率的符号翻转、与证据矛盾，所以不作主算法。"
                ),
            ]
        ),
        MethodsSection(topic: .referencePopulation, title: LocalizedCopy(en: "Reference population", zhHans: "参照人群"), paragraphs: [
            LocalizedCopy(
                en: "A body age the same as your real age means you're about typical for your age and sex. The reference isn't a \"health-optimized individual\"; otherwise a typical user would start out \"6 years older than actual.\"",
                zhHans: "身体年龄和实际年龄一样，意思是你和同龄、同性别的典型人差不多。参照不是「健康优化的个体」——否则典型用户一上来就会「比实际老 6 岁」。"
            ),
            LocalizedCopy(
                en: "The VO₂ max reference is the median for your age and sex in the FRIEND registry, measured on treadmills in US laboratories (Kaminsky 2015): at 40, about 40 mL/kg/min for a man and 28 for a woman. Walking speed is referenced to 1.3 m/s, and SRI to 81, the median of the Windred 2024 cohort.",
                zhHans: "VO₂ max 的参照是 FRIEND 登记库里同龄同性别的中位数，在美国的实验室用跑步机测得（Kaminsky 2015）：40 岁时，男性约 40 mL/kg/min，女性约 28。步速参照 1.3 m/s；SRI 参照 81（Windred 2024 队列的中位数）。"
            ),
            LocalizedCopy(
                en: "The sleeping resting heart rate reference points (60 bpm for men, 64 for women) come from WHOOP's healthspan thresholds, not population medians; you can change them in Settings.",
                zhHans: "睡眠静息心率的参照点（男 60、女 64 bpm）来自 WHOOP 的 healthspan 阈值，不是人群中位数；设置页可以改。"
            ),
        ]),
        MethodsSection(topic: .uncertainty, title: LocalizedCopy(en: "Uncertainty", zhHans: "不确定度"), paragraphs: [
            LocalizedCopy(
                en: "Body age is a comparison, not a measurement to the year. Each week's number is stored with a range, which the app doesn't show: typically about ±2–3 years with a VO₂ max calibration and about ±4–6 years without one. The range combines the 95% confidence intervals of each hazard ratio, the low and high ends of the retention ratios, b ∈ [0.085, 0.10], ±1.96 standard deviations of the Kalman posterior, and systematic sensor bias. Without a calibration, the biggest part is the watch's estimate of VO₂ max.",
                zhHans: "身体年龄是一次比较，不是精确到一岁的测量。每周的数字都带着一个区间一起存下，app 不显示它：典型宽度是做过 VO₂ max 校准时约 ±2–3 岁，没做时约 ±4–6 岁。区间合起来的是：各风险比的 95% 置信区间、保留比的上下端、b ∈ [0.085, 0.10]、卡尔曼后验 ±1.96 个标准差、传感器系统偏置。没做校准时，最大的一块是手表对 VO₂ max 的估计。"
            ),
            LocalizedCopy(
                en: "The range stays off the page because most of it is the same every week, so it can't tell you whether you are changing. Where the number goes over a few months can.",
                zhHans: "区间不上页面，是因为它大半每周都一样，说明不了你有没有变化；看数字在几个月里往哪走，才看得出。"
            ),
            LocalizedCopy(
                en: "The displayed whole number has hysteresis: it only changes when the posterior mean crosses x.5 and stays on the same side for two weekly updates in a row, or when the cumulative change exceeds that measure's minimal detectable change (MDC95). Body age updates once a week, on Mondays, and is frozen the rest of the time.",
                zhHans: "显示的整数有滞后：后验均值越过 x.5、且连续两次周更都在同侧，或累计变化超过该指标的最小可检测变化（MDC95），才改显示。身体年龄每周一更新一次，其余时间冻结。"
            ),
        ]),
        MethodsSection(
            topic: .vo2Calibration,
            title: LocalizedCopy(en: "A lab VO₂ max corrects for your watch", zhHans: "实测的 VO₂ max 可以校正手表"),
            paragraphs: [
                LocalizedCopy(
                    en: "Apple Watch's VO₂ max is an estimate, and the direction of its systematic error varies by person: in highly fit people it underestimates by about 6 mL/kg/min, while across a broad range of fitness the average error is only about 1.4.",
                    zhHans: "Apple Watch 的 VO₂ max 是估计值，系统偏差方向因人而异：高体能人群约低估 6 mL/kg/min，宽体能样本的平均偏差只有约 1.4。"
                ),
                LocalizedCopy(
                    en: "When the watch reads low for you, body age reads older than it should. Once you enter a measured value from a lab or running test in Settings, the app computes the offset from the cardio fitness it counts at that moment (your watch's average over the last 60 days), stores it, and never recalculates it; recalculating every week would pin VO₂ max to the lab value forever and miss any later change. Without a measured value, the stored range carries an extra bias term of about ±2.6 years.",
                    zhHans: "手表对你偏低时，身体年龄就会偏大。在设置页填一次实验室或跑步测试的实测值后，app 用「填入当时」算进去的心肺适能（手表近 60 天的平均）算出偏差并存下来，之后不再重算——每周重算会把 VO₂ max 永远钉在实验室值上，跟踪不到之后的变化。没有实测值时，存下的区间多带一项约 ±2.6 岁的偏置。"
                ),
            ]
        ),
        MethodsSection(topic: .shrinkage, title: LocalizedCopy(en: "Shrinkage factor s(age)", zhHans: "收缩系数 s(年龄)"), paragraphs: [
            LocalizedCopy(
                en: "The older you are, the less remaining life the same hazard ratio stands for: risk-equivalent age is an upper bound on the difference in remaining life (Pang & Hanley 2021). So microlives, which count time, are multiplied by a shrinkage factor: 1.0 under 45, 0.9 for 45–54, 0.8 for 55–64, and 0.7 for 65 and older.",
                zhHans: "年龄越大，同样的风险比对应的剩余寿命越少——风险等效年龄是剩余寿命差的上界（Pang & Hanley 2021）。微生命算的是时间，所以要乘一个收缩系数：45 岁以下 1.0，45–54 岁 0.9，55–64 岁 0.8，65 岁及以上 0.7。"
            ),
            LocalizedCopy(
                en: "Body age isn't multiplied by it (since age engine 3.8.0). It is a difference in age, and the same hazard ratio is worth about the same number of years at every age.",
                zhHans: "身体年龄不乘它（年龄引擎 3.8.0 起）：它是年龄的差，同样的风险比在哪个年龄都差不多值同样的岁数。"
            ),
        ]),
        MethodsSection(
            topic: .remainingLifeExpectancy,
            title: LocalizedCopy(en: "Remaining life expectancy and life tables", zhHans: "剩余寿命期望与寿命表"),
            paragraphs: [
                LocalizedCopy(
                    en: "The microlife conversion factor is k = 17,532 × s(age) / (remaining life expectancy × 365.25). Remaining life expectancy (RLE) comes from your region's life table by sex and age and updates with your birthday; for a 35-year-old man it's about 45 years, so k ≈ 1.07.",
                    zhHans: "微生命的换算系数 k = 17,532 × s(年龄) / (剩余寿命期望 × 365.25)。剩余寿命期望（RLE）取所在地寿命表按性别与年龄的值，随生日自动更新；35 岁男性约 45 年，k ≈ 1.07。"
                ),
                LocalizedCopy(
                    en: "Your region follows the device's Region setting by default (not its language). Five tables are built in: China, the United States, Japan, the United Kingdom, and a world average. If your region isn't one of these, the world average is used, whose k is about 10–20% higher than the country tables; you can pick one manually in Settings.",
                    zhHans: "所在地默认跟随设备的「地区」设置（不是语言）。内置中国、美国、日本、英国与世界平均五张表；地区不在其中时用世界平均表，它的 k 比各国表高约 10–20%——可以在设置页手动选。"
                ),
            ]
        ),
        MethodsSection(
            topic: .microlifeLimits, title: LocalizedCopy(en: "Six limits of microlives, in plain language", zhHans: "微生命的六条限制（通俗版）"),
            paragraphs: [
                LocalizedCopy(
                    en: "What follows is a plain-language paraphrase of the method's limits described in Spiegelhalter 2012, not a line-by-line translation.",
                    zhHans: "以下是对 Spiegelhalter 2012 方法限制的通俗转述，不是原文逐条翻译。"
                ),
                LocalizedCopy(
                    en: "1. It comes from associations in observational studies; cause and effect hasn't been proven, and some associations may come from confounding factors.",
                    zhHans: "一、它来自观察性研究的关联，因果没有被证明；有些关联可能是混杂因素造成的。"
                ),
                LocalizedCopy(
                    en: "2. It describes the average effect of doing something every day over the long term, not a single exposure: taking fewer steps today doesn't mean you lost some number of minutes of life today.",
                    zhHans: "二、它说的是「长期每天都这样」的平均效果，不适用于单次暴露：今天少走了几步，不等于今天少活了多少分钟。"
                ),
                LocalizedCopy(
                    en: "3. It's a population average, not a prediction for you; the same habit can play out very differently in different people.",
                    zhHans: "三、它是人群平均，不是对你个人的预测；同样的习惯落在不同人身上差别很大。"
                ),
                LocalizedCopy(
                    en: "4. It assumes hazard ratios stay roughly constant through adulthood and extrapolates them over remaining life along the Gompertz curve.",
                    zhHans: "四、它假设风险比在整个成年期大致不变，并按 Gompertz 曲线外推到剩余寿命。"
                ),
                LocalizedCopy(
                    en: "5. The effects of several habits are simply added, while the real combined effect may be larger or smaller than the sum.",
                    zhHans: "五、几个习惯的效应按相加处理，而真实的组合效应可能大于或小于相加。"
                ),
                LocalizedCopy(
                    en: "6. The underlying studies are very uncertain, and converting them to minutes creates false precision; that's why the screen never shows this number, and internally it's always carried with its range.",
                    zhHans: "六、原始研究的不确定性很大，折算成分钟后看起来的精确是假的；所以画面上不显示这个数，内部也带着区间一起算。"
                ),
            ]
        ),
        MethodsSection(
            topic: .acuteBenignCauses, title: LocalizedCopy(en: "Everyday reasons behind short-term alerts", zhHans: "短期提醒的日常原因"),
            paragraphs: [
                LocalizedCopy(
                    en: "When overnight measures (HRV, resting heart rate, respiratory rate, skin temperature) suddenly shift, common everyday reasons include alcohol, a short night, travel and jet lag, hard training, a vaccine response, your menstrual cycle, and a warm bedroom. These alerts only describe changes in your data; they aren't a judgment about your health.",
                    zhHans: "夜间指标（HRV、静息心率、呼吸率、皮温）突然偏离，常见的日常原因有：饮酒、睡得少、旅行与时差、大强度训练、疫苗反应、月经周期、卧室过热。这些提示只描述数据的变化，不是对身体状况的判断。"
                ),
                LocalizedCopy(
                    en: "The picture never names a short-term alert: the hill gets steeper as your recovery drops, and for some mornings you may look old after “a few hard nights”. The detector's threshold is calibrated to an average run length (ARL) of 120 nights: with no real change, it raises a false alarm about once every 120 nights on average, or roughly three meaningless alerts a year. In Settings you can turn off Strain alerts and have this app watch only long-term trends.",
                    zhHans: "画面上从不点名短期提醒：恢复变低，坡就变陡；也可能有几个早上，因为「这几晚没歇好」把你画得显老。检测器的门槛按平均运行长度（ARL）校准到 120 晚：没有真实变化时，平均约 120 晚误报一次，也就是一年约 3 次没有意义的提示。设置里可以关掉「负荷提醒」，本 app 只看长期。"
                ),
            ]
        ),
        MethodsSection(
            topic: .transientImmuneCost,
            title: LocalizedCopy(en: "The cost of relabeling a \"short change\"", zhHans: "「短暂的变化」撤销的代价"),
            paragraphs: [
                LocalizedCopy(
                    en: "If every channel is back to normal by the third or fourth night after a short-term alert, the app relabels those nights as a \"short change, now settled\" (a vaccine response, for example), and they don't count toward long-term trends.",
                    zhHans: "如果一次负荷提醒之后第 3–4 夜所有通道都回到常态，app 会把那几夜改标为「短暂的变化，已回稳」（例如疫苗反应），不进入长期趋势。"
                ),
                LocalizedCopy(
                    en: "The cost: a real but quickly passing strain on your body gets relabeled the same way; in the first two nights of summary data, a vaccine response can't be told apart from other kinds of strain. There's no data yet on how often a real strain gets relabeled this way.",
                    zhHans: "代价：一段真实但很快就过去的身体负荷也会这样被撤销；疫苗反应与其它负荷在前两夜的汇总数据上分不开。这样被撤销的真实负荷有多少，目前没有数据。"
                ),
            ]
        ),
        MethodsSection(topic: .alcohol, title: LocalizedCopy(en: "Alcohol isn't recorded", zhHans: "饮酒没有被记录"), paragraphs: [
            LocalizedCopy(
                en: "Alcohol is one of the largest unobserved influences on overnight HRV and resting heart rate, but WHOOP's API doesn't provide Journal entries. So the coefficients in the model can only be called associations.",
                zhHans: "饮酒是影响夜间 HRV 与静息心率最大的未观测因素之一，但 WHOOP 的 API 不提供 Journal 记录。所以模型里的系数只能称为「关联」。"
            ),
            LocalizedCopy(
                en: "You can import journal_entries.csv from a WHOOP data export in Settings for after-the-fact analysis; it doesn't change the passive daily flow.",
                zhHans: "WHOOP 数据导出里的 journal_entries.csv 可以在设置页导入，用于事后分析；它不改变每天的被动流程。"
            ),
        ]),
        MethodsSection(topic: .forecastModel, title: LocalizedCopy(en: "The energy forecast is a population model", zhHans: "精力预报是人群模型"), paragraphs: [
            LocalizedCopy(
                en: "The weather comes from Borbély's two-process model (sleep pressure plus circadian rhythm), with added terms for sleep inertia, exercise, and sleep debt built up over the past two weeks. The time constants (18.2 hours awake, 4.2 hours asleep) come from laboratory EEG fits, the circadian phase is approximated from your usual wake time, and the size of the afternoon dip term rests only on review-level evidence.",
                zhHans: "天气来自 Borbély 的两过程模型（睡眠压力 + 昼夜节律），加睡眠惯性、运动与近两周累积的睡眠欠账三项。时间常数（醒着 18.2 小时、睡着 4.2 小时）来自实验室脑电拟合，昼夜相位用你的习惯起床时刻近似，午后低谷那一项的幅度只有综述级证据。"
            ),
            LocalizedCopy(
                en: "A long workout (60 minutes or more) or a hard one (10 minutes or more in heart rate zones 4–5) makes the next hour or two heavier. Everyday exercise starts out neutral, and your energy answers can teach it to brighten the forecast instead, since a single bout of moderate exercise tends to raise energy. Days awake longer than 16 hours in the past two weeks add a small weight that fades over about a week, so a run of short nights still shows even after one good night.",
                zhHans: "长时间（60 分钟以上）或高强度（心率 4–5 区累计 10 分钟以上）的锻炼之后一两个小时天气偏沉。日常运动一开始不加不减，你的精力回答可以把它调成「运动后更晴」——一次中等强度的运动通常让人更有精神。近两周里醒着超过 16 小时的那些天会留下一点分量，大约一周淡去，所以连着几晚睡得少，即使昨晚睡够了也看得出来。"
            ),
            LocalizedCopy(
                en: "Your personal inputs are last night's sleep, any nap the app has recorded since you woke, and your exercise times, so it's a population model shaped by your sleep, not a measurement. It's a forecast, not your current state, and when it's wrong it will still sound sure of itself.",
                zhHans: "你个人的输入是昨夜的睡眠、起床后 app 已记下的小睡与运动时段，所以它是「人群模型经你的睡眠调制」，不是测量。它是预报，不是你此刻的状态；说错的时候也会说得很笃定。"
            ),
            LocalizedCopy(
                en: "Only your answers to the energy question under “How do you feel?” calibrate it, and only the last check-in in each part of the day counts: if it skipped the energy question, that part of the day has no energy answer. Focus session ratings and your answer to how you feel are kept separately and don't calibrate it, because they answer different questions. Once 30 energy answers have accumulated, every 4 weeks the threshold, the afternoon component, the everyday-exercise term, and the sleep-debt weight each move at most one step on a small grid, choosing the combination where ratings are most clearly lower when it's \"raining\"; the time constants can't be identified, so they aren't tuned. The result is your own personal parameters.",
                zhHans: "校准只用「感觉怎样？」里「精力呢？」那一问的回答，同一时段只算最后一次打卡：那次没答精力，这个时段就没有精力回答。专注的自评和你答的感觉另外记着，不拿来校准，因为它们问的是别的事。攒够 30 条精力回答后，每 4 周把阈值、午后分量、日常运动项与睡眠欠账的分量各在一个小网格上最多挪一格，挑「下雨时评分偏低」最明显的那一组；时间常数识别不出来，不调。调出来的是你个人的参数。"
            ),
            LocalizedCopy(
                en: "Once 20 energy answers have accumulated, the app also keeps score: how often the weather matched your energy rating (low, middle, or high), next to two simple rules, always saying cloudy and repeating your previous energy answer, with each answer checked against the settings in use at the time. If the forecast isn't beating them, this page says so.",
                zhHans: "攒够 20 条精力回答后还会记分：天气与精力评分（低、中、高三档）对上的比例，与两个简单规则——一直报多云、照抄上一条精力回答——并排，每条都按当时在用的参数去对。预报赢不了它们，这一页会照直说。"
            ),
        ]),
        MethodsSection(topic: .activityRecognitionLag, title: LocalizedCopy(en: "Posture lags behind", zhHans: "姿态有延迟"), paragraphs: [
            LocalizedCopy(
                en: "Whether you're drawn sitting, walking, or running comes from Apple Watch heart rate and steps, judged in 5-minute buckets. The watch doesn't sync to the phone in real time; background delivery can be as slow as about once an hour.",
                zhHans: "画里的你坐着、走着还是在跑，来自 Apple Watch 的心率与步数，按 5 分钟一桶判定。手表同步到手机不是实时的，后台交付最慢约每小时一次。"
            ),
            LocalizedCopy(
                en: "So the posture in a widget may reflect you from a few minutes to an hour ago; the app screen queries the last 15 minutes as soon as you open it, so it's accurate. Where the person moves on your Home Screen, the small things they do there, looking around, sitting down for a while, sleeping at night, follow the clock, not what you are doing. Once the watch app (a later version) is in place, this lag will shrink to seconds.",
                zhHans: "所以组件里的姿态可能是几分钟到一小时前的你；打开 app 的那一屏会即时查询最近 15 分钟，是准的。如果桌面上的小人会动，他四处看看、坐下歇会儿、夜里睡觉这些小动作是跟着钟点走的，不是你此刻在做的事。手表端（后续版本）到位后这个延迟会缩短到秒级。"
            ),
        ]),
        MethodsSection(
            topic: .deviceMigration, title: LocalizedCopy(en: "Moving to a new phone takes a manual import", zhHans: "换手机要手动导入"),
            paragraphs: [
                LocalizedCopy(
                    en: "To keep your health data from reaching the cloud through iCloud Backup, the app's storage is excluded from backups. When you switch phones, use Export encrypted backup in Settings on the old phone, move the file to the new phone, and use Import backup there.",
                    zhHans: "为了不让健康数据经 iCloud 备份上云，本 app 的存储文件排除在备份之外。换手机时，在旧手机的设置页「加密导出」，把文件传到新手机后「导入」。"
                ),
                LocalizedCopy(
                    en: "If you don't import, your baselines, daily results, and focus history start over on the new phone; the original data in WHOOP and the Health app isn't affected.",
                    zhHans: "不导入的话，新手机上的基线、结算与专注记录从头开始；WHOOP 与健康 app 里的原始数据不受影响。"
                ),
            ]
        ),
        MethodsSection(
            topic: .experimentPower, title: LocalizedCopy(en: "What a personal experiment can show", zhHans: "个人实验能看出多少"),
            paragraphs: [
                LocalizedCopy(
                    en: "In reading focus, a session's first reading block always has the day's own length, the one the focus button names, so it isn't compared. After it, the walk break length (5 or 10 minutes) and the reading block length (25 or 50 minutes) are each randomized independently with 50% probability; for the first 12 months the probabilities are fixed and never adjusted based on results. Effects are compared using your rating at the end of each block. A session isn't randomized on a day with a short-term alert, if you've changed today's rhythm for that level in Settings, or if you've turned the experiment off in Settings.",
                    zhHans: "读书专注里，每一场的第一个读段总是当天该有的长度，就是专注按钮上写的那个数，所以不参加比较。从它之后，走动段的长短（5 或 10 分钟）与读段的长短（25 或 50 分钟）各按 50% 的概率独立随机安排；前 12 个月概率固定，不看结果调整。用读完那一段时的自评比较效果。有负荷提醒的那天、你在设置里改过今天那一档的节奏、或在设置里关掉实验时，那一场不随机化。"
                ),
                LocalizedCopy(
                    en: "Randomizing within one person has very little power. Results can be checked at any time, and you can stop as soon as you see one (confidence sequences); the price is this: the effect detectable with 80% certainty is about 1.0 standard deviation with 60 qualifying reading blocks, about 0.64 with 150, and about 0.42 with 365. A test checked only once at a fixed sample size would give 0.7 / 0.5 / 0.3, so being able to look and stop anytime costs about 1.5 times as much. Within a year you can probably only tell \"clearly helps\" from \"doesn't help.\"",
                    zhHans: "一个人做随机化，功效很低。结果随时可以看、看到就可以停（置信序列），为此付出的代价是：有 80% 把握看出的效应，60 个合格读段约 1.0 个标准差，150 个约 0.64，365 个约 0.42。只在固定样本量时看一次的检验是 0.7 / 0.5 / 0.3——随时可看、可停的代价约 1.5 倍。一年内大概只能区分「明显有效」和「无效」。"
                ),
                LocalizedCopy(
                    en: "Results appear in only four forms: \"looks like it helps\" (the confidence sequence's lower bound > 0), \"possibly the opposite\" (upper bound < 0), \"probably no difference\" (the whole confidence sequence lies within half a point either way on the five-point rating), and \"still watching\" for everything else. Until a factor has 60 qualifying reading blocks and reading blocks on 56 days, only \"still watching\" is shown: with too few days, the day-clustered variance estimate is too narrow, and in simulations false alarms rise from 5% to about 11%. It also stays at \"still watching\" while how often blocks get finished or rated clearly differs between the two options, and while the effect over the last 4 weeks is fading it holds back \"looks like it helps\" and \"possibly the opposite\" (but not \"probably no difference\"). No numeric range is shown, and nothing appears on the scene or the widget.",
                    zhHans: "结果只以四种说法出现：「看起来有帮助」（置信序列的下界 > 0）、「可能反效果」（上界 < 0）、「大概没差别」（整个置信序列落在五点自评的正负半分以内）、其余一律「还在观察」。每个因子不满 60 个合格读段、或有读段的日子不满 56 天时，只显示「还在观察」：日子太少时，逐日相关的方差估计偏窄，模拟里误报会从 5% 升到约 11%。两档之间读完或自评的比例明显不同时，也停在「还在观察」；近 4 周的效应在衰减时，先不下「看起来有帮助」或「可能反效果」（「大概没差别」不受影响）。不显示数值区间，也不在画面与组件上出现。"
                ),
                LocalizedCopy(
                    en: "When a result is settled: a factor is settled only when two weeks in a row of weekly analysis land on the same side, with \"looks like it helps\" on one side and \"probably no difference\" or \"possibly the opposite\" on the other (a week with no new qualifying reading blocks doesn't count: looking at the same data twice isn't a second conclusion). If it \"helps,\" the more active option is fixed (walk 10 minutes, or get up after 25 minutes of reading); otherwise the less active option is fixed. That factor stops being randomized from then on, and the other one continues as usual. A factor still unsettled a full year after its first randomization counts as showing no difference and returns to the rhythm table. Settled results become your default rhythm for each level; a rhythm you've changed in Settings takes priority, and experiment results never overwrite it. If you turn the experiment off, rhythms already settled stay in effect.",
                    zhHans: "什么时候定下来：某个因子连续两周的每周分析落在同一边，才定案——「看起来有帮助」是一边，「大概没差别」与「可能反效果」是另一边（那一周没有新的合格读段就不算数：同一批数据看第二遍不是第二次结论）。「有帮助」就固定用多动的那一档（走 10 分钟，或读 25 分钟就起身），另一边就固定用少动的那一档；这个因子从此不再随机，另一个照常。从第一次随机算起满一年仍没定案的因子，按看不出差别处理，回到节奏表。定下来的结果成为你每一档的默认节奏；你在设置里改过的节奏优先，实验结果不会改写它。关掉实验后，已定下来的默认节奏照旧生效。"
                ),
                LocalizedCopy(
                    en: "How ratings are recorded: when each walk break starts (the moment you're reminded to get up and walk), the app asks you to rate the block you just finished with a single tap, from the reminder, in the app, or on the Live Activity; the first tap counts. Only ratings given within 30 minutes of the walk break starting enter the main analysis. The single tap at the end of a session is still recorded, but it only goes into a sensitivity check that reports direction alone: where you stop can itself differ between the two options (people reading 25 or 50 minutes stop in different places), so relying on how the last block felt would carry that selection bias. Reading blocks shorter than 10 minutes and sessions closed automatically by the 3-hour limit don't enter the experiment; heart rate during reading is recorded for every block. If you turn off ratings in Settings, you won't be asked, and the experiment has only two kinds of outcomes left: heart rate during reading and that night's recovery.",
                    zhHans: "自评怎么记：每个走动段开始时（也就是提醒你起身走走的那一刻），app 请你用一次点击给刚读完的那一段打分——在提醒里、app 里或实时活动上点都可以，先点的那一次算数。只有走动段开始后 30 分钟内给出的这一分进主分析。会话结束时的那一次点击照样记下，但只进一个只看方向的敏感性分析：停在哪一段本身可能随两档不同（读 25 和读 50 分钟的人停在不同的地方），只看最后一段的感受会带上这层选择偏倚。不足 10 分钟的读段、被 3 小时兜底自动收尾的会话不进实验；读段内的心率每段都有。在设置里关掉自评后，不再请你打分，实验只剩读段内的心率与当夜恢复这两类结果。"
                ),
            ]
        ),
        MethodsSection(topic: .nightShift, title: LocalizedCopy(en: "Sleep midpoint for night-shift workers", zhHans: "夜班用户的睡眠中点"), paragraphs: [
            LocalizedCopy(
                en: "When the behavior layer looks for drift in your sleep midpoint, it wraps the midpoint to within 12 hours of 3 AM local time, which puts the discontinuity at 3 PM. Regular schedules (midpoint between 2 and 5 AM) aren't affected at all.",
                zhHans: "行为层看「睡眠中点」的漂移时，把中点相对当地凌晨 3 点折到前后 12 小时以内，不连续点落在下午 3 点。常规作息（中点在凌晨 2–5 点）完全不受影响。"
            ),
            LocalizedCopy(
                en: "If you work nights and your sleep midpoint falls around 3 PM, the midpoint jumps between the two ends, and the behavior layer's read on schedule drift becomes unreliable. This version has no special handling for night shifts.",
                zhHans: "如果你上夜班、睡眠中点在下午 3 点前后，中点会在两端来回跳，行为层对作息漂移的判断会失真。本版没有为夜班单独处理。"
            ),
        ]),
        MethodsSection(
            topic: .sleepRegularityApproximation,
            title: LocalizedCopy(en: "Sleep regularity is slightly overestimated", zhHans: "睡眠规律性会略高估"),
            paragraphs: [
                LocalizedCopy(
                    en: "The Sleep Regularity Index (SRI) is based on whether you're asleep or awake at the same minute on consecutive days. WHOOP's API only gives the start and end of each sleep, not the times you woke during the night, so those awake minutes are counted as sleep and SRI comes out slightly high.",
                    zhHans: "睡眠规律性指数（SRI）按「相邻两天同一分钟是否同为睡着或醒着」计算。WHOOP 的 API 只给整段睡眠的起止，不给夜里醒来的片段，所以夜间醒着的那些分钟被当成睡着，SRI 会略高估。"
                ),
            ]
        ),
    ]
}
