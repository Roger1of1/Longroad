import Foundation

extension ActionConstants {

    /// 动作文案（规格 8.5、10.6、15「组件文本」）。模板是**占位**（规格 8.5 的示例 + 每条至少一个等价说法），UI 阶段定稿；
    /// 定稿时只换这里的字符串，换措辞不换 `ActionEngine.libraryTag`。`ActionLibrary` 引用这里，`ActionCopy` 渲染。
    ///
    /// 约束（测试逐条钉住）：收益框架、具体可完成、一次性；代入参数极值后 ≤ 12 字（字幕行小号）；不含禁用词；
    /// 除 `{N}` `{X}` `{M}` 代入的动作参数外不含数字（规格 10.6「无数字原则」针对度量，动作参数不是度量）。
    public enum Copy {

        /// A：走 N 分钟（规格 8.5 示例「今天走 25 分钟，够了」）。
        public static let walk: [String] = ["今天走 {N} 分钟，够了", "走 {N} 分钟就好"]
        /// B：X 前躺下（规格 8.5 示例「今晚 23:00 前躺下」）。
        public static let bedtime: [String] = ["今晚 {X} 前躺下", "{X} 前上床"]
        /// C：多睡 M 分钟（规格 8.5 示例「今晚多睡 40 分钟」）。
        public static let extraSleep: [String] = ["今晚多睡 {M} 分钟", "今晚补 {M} 分钟觉"]
        /// D：别上强度（规格 8.5 示例「今天别上强度」）。
        public static let easyDay: [String] = ["今天别上强度", "今天轻松点动"]
        /// E：空行。E 的措辞是 `consolidation` 里按被巩固的动作选的巩固句。
        public static let hold: [String] = [""]
        /// W：本周补一次户外有氧（周报的「一件事」，不上字幕行）。
        public static let weeklyAerobic: [String] = ["本周补一次户外有氧", "这周出门快走或跑一次"]

        /// E 巩固句（规格 8.2 E「巩固型措辞」、8.5 示例「昨晚睡够了，今天照旧」；好转日的定义见裁定 R-A17）：按昨日被采纳的
        /// 动作选句，每个 ≥ 2 句轮换。键只有 A–D：E 与 W 不会被巩固。
        public static let consolidation: [ActionID: [String]] = [
            .walk: ["昨天走够了，今天照旧", "走得不错，照旧就好"],
            .bedtime: ["昨晚睡得早，今天照旧", "作息稳住了，照旧就好"],
            .extraSleep: ["昨晚睡够了，今天照旧", "睡够了，照旧就好"],
            .easyDay: ["缓过来了，今天照旧", "歇好了，照常就行"],
        ]

        /// 一条动作的模板（按 `ActionID`）。
        public static func templates(_ id: ActionID) -> [String] {
            switch id {
            case .walk: walk
            case .bedtime: bedtime
            case .extraSleep: extraSleep
            case .easyDay: easyDay
            case .hold: hold
            case .weeklyAerobic: weeklyAerobic
            }
        }

        /// 占位符：A 的 N（分钟）、B 的 X（当地钟点 "HH:mm"）、C 的 M（分钟）。
        public static let walkPlaceholder = "{N}"
        public static let bedtimePlaceholder = "{X}"
        public static let extraSleepPlaceholder = "{M}"

        /// 字幕行 ≤ 12 字（规格 10.6「场景底部一行 ≤ 12 字（中号 ≤ 20 字）」、15「组件文本」）。规格 8.5 的 ≤ 20 是中号的上限，
        /// 小号更紧，全部文案按 12 写（W 不上字幕行，也按 12 写，留给周报标题的余量）。
        public static let maxCharacters: Int = 12

        /// 禁用词：规格 8.5「应该 / 必须 / 风险 / 死亡 / 疾病 / 你的年龄增加了」；7.4「文案不出现『疾病 / 风险 / 死亡』，
        /// 不出现 ARL、后验等统计术语」；10.6「『微生命』三个字也不出现」「ARL、后验概率、置信序列等统计术语只在方法页出现」。
        public static let forbiddenWords: [String] = [
            "应该", "必须", "风险", "死亡", "疾病", "你的年龄增加了", "微生命", "ARL", "后验", "置信序列",
        ]
    }
}
