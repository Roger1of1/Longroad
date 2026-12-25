import Foundation
import VitalsCore

extension ActionConstants {

    /// 动作文案（规格 8.5 及其英文部分、10.6、15「组件文本」；阶段 5 copy-en）。每句两种语言（`LocalizedCopy`），同一动作、
    /// 同一组占位符。模板是**占位**（规格 8.5 的示例 + 每条至少一个等价说法），UI 定稿时再定；定稿时只换这里的字符串，
    /// 换措辞不换 `ActionEngine.libraryTag`：旧决定按现在的字重渲染。The walk's and the easy day's words are of 25 December 2026 (D-UI-25):
    /// until then "A {N}-min walk will do" / 走 {N} 分钟就好, and 今天别上强度, whose 强度 nobody outside a gym says.
    /// `ActionLibrary` 引用这里，`ActionCopy` 渲染。
    ///
    /// 约束（测试逐条钉住，两种语言）：收益框架、具体可完成、一次性；代入参数极值后不超 `budget`（A–E 字幕小号：中文 12、
    /// 英文 22 字符且字幕字体下不宽于 12 个汉字；W 周报正文按中号）；不含 `ForbiddenList` 三张表的词；除 `{N}` `{X}` `{M}`
    /// 代入的动作参数外不含数字（规格 10.6「无数字原则」针对度量，动作参数不是度量）；英文无感叹号、字幕行不加句号。
    public enum Copy {

        /// A：走 N 分钟（"Walk 25 min today" / 今天走 25 分钟）。
        public static let walk: [LocalizedCopy] = [
            LocalizedCopy(en: "Walk {N} min today", zhHans: "今天走 {N} 分钟"),
            LocalizedCopy(en: "Take a {N}-min walk", zhHans: "出门走 {N} 分钟"),
        ]
        /// B：X 前躺下（规格 8.5 示例「今晚 23:00 前躺下」/ "In bed by 11 PM"）。
        public static let bedtime: [LocalizedCopy] = [
            LocalizedCopy(en: "In bed by {X}", zhHans: "今晚 {X} 前躺下"),
            LocalizedCopy(en: "Get to bed by {X}", zhHans: "{X} 前上床"),
        ]
        /// C：今晚提前 M 分钟上床（`actions-v2`，阶段 7 Task 27、裁定 R-P7-36：保护作息规律，不说「多睡」——多睡常靠晚起，打乱节律）。
        /// 英文按字幕小号 22 字符压短（计划原句 "In bed {M} min earlier tonight" 放不下）。
        public static let extraSleep: [LocalizedCopy] = [
            LocalizedCopy(en: "To bed {M} min earlier", zhHans: "今晚提前 {M} 分钟上床"),
            LocalizedCopy(en: "In bed {M} min sooner", zhHans: "今晚早 {M} 分钟躺下"),
        ]
        /// C 在 `actions-v1` 的措辞（多睡 M 分钟，规格 8.5 示例「今晚多睡 40 分钟」/ "Sleep 40 min more"）：只用来重新渲染 1.1.0 的旧决定。
        public static let extraSleepV1: [LocalizedCopy] = [
            LocalizedCopy(en: "Sleep {M} min more", zhHans: "今晚多睡 {M} 分钟"),
            LocalizedCopy(en: "Add {M} min of sleep", zhHans: "今晚补 {M} 分钟觉"),
        ]
        /// D：今天轻松点（"Take it easy today"）。
        public static let easyDay: [LocalizedCopy] = [
            LocalizedCopy(en: "Take it easy today", zhHans: "今天轻松点"),
            LocalizedCopy(en: "Keep it light today", zhHans: "今天别太累"),
        ]
        /// E：空行，没有模板。E 的措辞是 `consolidation` 里按被巩固的动作选的巩固句。
        public static let hold: [LocalizedCopy] = []
        /// W：本周补一次户外有氧（周报的「一件事」，不上字幕行）。
        public static let weeklyAerobic: [LocalizedCopy] = [
            LocalizedCopy(en: "Add one outdoor cardio session", zhHans: "本周补一次户外有氧"),
            LocalizedCopy(en: "Get outside for a brisk walk or run", zhHans: "这周出门快走或跑一次"),
        ]

        /// E 巩固句（规格 8.2 E「巩固型措辞」、8.5 示例「昨晚睡够了，今天照旧」；好转日的定义见裁定 R-A17）：按昨日被采纳的
        /// 动作选句，每个 ≥ 2 句轮换。键只有 A–D：E 与 W 不会被巩固。
        public static let consolidation: [ActionID: [LocalizedCopy]] = [
            .walk: [
                LocalizedCopy(en: "Good walk. Same today", zhHans: "昨天走够了，今天照旧"),
                LocalizedCopy(en: "Walking well. Carry on", zhHans: "走得不错，照旧就好"),
            ],
            .bedtime: [
                LocalizedCopy(en: "Early night. Carry on", zhHans: "昨晚睡得早，今天照旧"),
                LocalizedCopy(en: "Steady rhythm. Keep it", zhHans: "作息稳住了，照旧就好"),
            ],
            .extraSleep: [
                LocalizedCopy(en: "Slept enough. Carry on", zhHans: "昨晚睡够了，今天照旧"),
                LocalizedCopy(en: "Slept well. Keep it up", zhHans: "睡够了，照旧就好"),
            ],
            .easyDay: [
                LocalizedCopy(en: "Recovered. Carry on", zhHans: "缓过来了，今天照旧"),
                LocalizedCopy(en: "Rested well. As usual", zhHans: "歇好了，照常就行"),
            ],
        ]

        /// 一条动作的模板（按 `ActionID`；`library` 是决定的库标签，`actions-v1` 的 C 取旧措辞，其余与当前相同）。
        public static func templates(_ id: ActionID, library: String = ActionEngine.libraryTag) -> [LocalizedCopy] {
            switch id {
            case .walk: walk
            case .bedtime: bedtime
            case .extraSleep: library == ActionEngine.legacyLibraryTagV1 ? extraSleepV1 : extraSleep
            case .easyDay: easyDay
            case .hold: hold
            case .weeklyAerobic: weeklyAerobic
            }
        }

        /// 占位符名（模板里写作 `{N}` 等）：A 的 N（分钟）、B 的 X（当地钟点，`ClockText`）、C 的 M（分钟）。
        public static let walkPlaceholder = "N"
        public static let bedtimePlaceholder = "X"
        public static let extraSleepPlaceholder = "M"

        /// 这条动作的文案按哪一档长度写：A–E 上字幕行，按小号（规格 10.6「≤ 12 字（中号 ≤ 20 字）」；8.5 的 ≤ 20 是中号的上限，
        /// 小号更紧）；W 不上字幕行、只进周报正文，按中号（阶段 5 copy-en，裁定 R-P5-A1——英文的「本周补一次户外有氧」放不进小号）。
        public static func budget(_ id: ActionID) -> CopyBudget {
            id == .weeklyAerobic ? .subtitleMedium : .subtitleSmall
        }
    }
}
