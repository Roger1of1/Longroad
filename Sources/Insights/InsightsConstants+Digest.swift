import Foundation

extension InsightsConstants {
    /// 周报 v2（B5；裁定 R-P7-30，T24 往里加其余常量，校准清单第 71 条）。
    public enum Digest {
        /// 一周至多几句（按 `DigestTopic` 顺序）。
        public static let maximumSentences = 5
        /// 推送的那条发现必须出现在第几句（1 起；R-P7-30 的不变式）。
        public static let pushedFindingSentence = 2
    }
}
