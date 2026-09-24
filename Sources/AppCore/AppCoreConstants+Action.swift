import ActionEngine
import Foundation
import Ingestion

extension AppCoreConstants {

    // MARK: - 规格第 8 节：动作引擎的落库与接线（阶段 4b Task 16）

    /// 事件种类、App Group 键与读库窗口（阶段 4b 计划「命名与版本」表：新事件种类、SharedDefaults 新键）。
    /// 判定本身的常量都在 `ActionConstants`；这里只放 app 进程的落点与「读多远」。
    public enum Action {

        // MARK: 事件种类（detail 一律 `CanonicalJSON`）

        /// 一个结算周期的日动作决定（detail = `DailyActionDecision`）。同周期多条时最后一条为准（安全降级追加的替代决定）。
        public static let decisionEventKind = "actionDecision"
        /// 一条已投放动作的采纳判定（detail = `ActionAdoption`）：每条决定（日动作按 `cycleID`、W 按 `weekIndex`）至多一条。
        public static let adoptionEventKind = "actionAdoption"
        /// 派生触发的一次性校准（detail = `TriggerCalibrationRun`）：先落事件、再存状态。
        public static let calibrationEventKind = "actionTriggerCalibration"
        /// 只有 W 的周报收到的「有用 / 无关」（detail = `NotificationFeedback`，层记行为层）；不进 `DetectorTightening` 的读取（裁定 R-A18）。
        public static let feedbackEventKind = "actionFeedback"

        // MARK: App Group 键

        /// 派生触发的校准状态（`TriggerCalibrationState`，`CanonicalJSON`）。
        public static let calibrationDefaultsKey = "action.triggerCalibration"
        /// 本周的周动作决定（`WeeklyActionDecision`，`CanonicalJSON`，按 `weekIndex` 认）：HealthKit 读失败时回退它，
        /// 周报内容不因一次锁屏读失败而翻动（Task 16 规则 E）。
        public static let weeklyCacheDefaultsKey = "action.weeklyCache"

        // MARK: 读库窗口

        /// 日决定读多远的历史（按记录时刻 / 结算时刻，天）：决定要 [t − 60, t − 1]（`ActionConstants.decisionLookbackDays`），
        /// 再加 14 天余量（结算、`engineRun` 的记录时刻晚于周期本身；周期 t − 61 的白天步数给 t − 60 当「昨日」）。
        // 裁定值，规格未给：两周余量足以盖住补结算与同日重跑；更长只是多解码 `engineRun`（每条约 10 KB）。
        // D 的冷启动门「约 19 有效夜」（`TriggerContext.hrvNights`）也在这个窗里数：首个打分日后 74 天内即累计值，之后是近 74 天的
        // 下界——近 74 天连 19 个有效 HRV 夜都没有的人，SWC 带与单夜骤降本来就判不出（裁定 R-A20）。
        public static let historyLookbackDays = ActionConstants.decisionLookbackDays + 14

        /// 采纳：只看记录时刻在近 14 天内的决定（按周期取最后一条）。窗口最晚在决定后约 1 天关闭，加上顺延上限 3 天
        ///（`adoptionDeferralLimit`），14 天足够；更早的决定没判就不再判（app 两周没运行过）。
        // 裁定值，规格未给：有界才能让每次结算只读近两周的决定事件。
        public static let adoptionLookbackDays = 14

        /// 采纳输入暂时取不到时的顺延上限（裁定 R-A19）：窗口已关、但判据的输入这次取不到——HealthKit 读失败（锁屏、来源缓存未就绪）、
        /// 次夜已结算却仍是临时结算（C 要的 TST 还没打分）——**不落**采纳事件，下一次结算成功后再判；到「名义关闭时刻 + 72 小时」
        /// 仍取不到才落 `unassessable`，证据记原因（`deferralExpired` = 1 与读失败 / 未打分的原因码）。名义关闭时刻：A、D、W 是
        /// `AdoptionJudge.window` 的 `closesAt`；B、C（窗口是「下一个主睡眠」）取决定当地日的次日零点。
        // 裁定值，规格未给：一次锁屏或一次没打分的早晨不该让一条决定永远「不可判」（进采纳率的分母会系统性压低采纳率）；
        // 72 小时 = 三个清晨结算，覆盖一个长周末不开手机与 WHOOP 迟打分，再长则判定时点离行为太远（裁定 R-A19）。进校准清单第 38 条。
        public static let adoptionDeferralLimit: TimeInterval = 72 * 3_600

        /// 周候选读 VO2 max 样本的回看（天）：与年龄引擎的 60 日窗同一个（`AgeInputsBuilder.vo2MaxWindowDays`），
        /// 「超 4 周无合格样本」只看其中最近一个。
        public static let vo2LookbackDays = AgeInputsBuilder.vo2MaxWindowDays
    }
}
