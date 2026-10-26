import Foundation

/// 读段的计时形状：一页印好的纸，横线上的「字」随这一段过去的时间按阅读顺序写满（A2：计时只画形状、不出数字；样稿 `pageTimer`）。
/// 纯函数，只 import Foundation（例外 E10：云端探测包里测）；会话条目的视图按它画。
///
/// 一页是 270 × 62 的格：四条横线（y = 18、30、42、54），左右各留 11；「字」是一组固定的长短（种子 11 的 Lehmer 生成器，与样稿的
/// `rng(11)` 逐个相同），第一行缩进 12、最后一行只写到 62%——每次都一样地写满，不随机。
public enum ReadingPage {

    public static let width: Double = 270
    public static let height: Double = 62
    /// 左右留白。
    public static let padding: Double = 11
    public static let lineCount: Int = 4
    public static let firstLineY: Double = 18
    public static let lineSpacing: Double = 12

    /// 一个「字」：在第几行、从行首起的横坐标与长度（格的单位）。
    public struct Word: Sendable, Equatable {
        public let line: Int
        public let x: Double
        public let width: Double

        public init(line: Int, x: Double, width: Double) {
            self.line = line
            self.x = x
            self.width = width
        }
    }

    /// 写到哪：看得见的字（最后一个按光标截短）与钢笔光标的位置。
    public struct Fill: Sendable, Equatable {
        public let words: [Word]
        public let caretLine: Int
        /// 光标在行首起的横坐标（格的单位，不含左右留白）。
        public let caretX: Double

        public init(words: [Word], caretLine: Int, caretX: Double) {
            self.words = words
            self.caretLine = caretLine
            self.caretX = caretX
        }
    }

    /// 这一页的字（固定）。
    public static let words: [Word] = layout(seed: 11)

    /// 种子 → 一页的字（样稿 `WORDS`：每个字长 4 + round(r × 20)，字间 3.5，到行尾前 4 停）。
    public static func layout(seed: Int) -> [Word] {
        var state = seed
        func next() -> Double {
            state = (state * 16_807) % 2_147_483_647
            return Double(state - 1) / 2_147_483_646
        }
        let textWidth: Double = width - 2 * padding
        var result: [Word] = []
        for line in 0..<lineCount {
            var x: Double = line == 0 ? 12 : 0
            let end: Double = line == lineCount - 1 ? textWidth * 0.62 : textWidth
            while x < end - 4 {
                var wordWidth: Double = 4 + (next() * 20).rounded()
                if x + wordWidth > end { wordWidth = end - x }
                if wordWidth > 2 { result.append(Word(line: line, x: x, width: wordWidth)) }
                x += wordWidth + 3.5
            }
        }
        return result
    }

    /// 每行写到哪（最后一个字的右端）。
    static func lineEnds(_ words: [Word]) -> [Double] {
        (0..<lineCount).map { line in
            words.filter { $0.line == line }.map { $0.x + $0.width }.max() ?? 0
        }
    }

    /// 这一段过去了 `fraction`（0…1，钳住）时写到哪：按各行写满的长度依次铺，前面的行全写满，光标所在的行写到光标为止。
    public static func fill(_ fraction: Double, words: [Word] = words) -> Fill {
        let ends = lineEnds(words)
        let total: Double = ends.reduce(0, +)
        let clamped: Double = fraction.isFinite ? min(max(fraction, 0), 1) : 0
        var left: Double = clamped * total
        var line = 0
        while line < lineCount - 1, left > ends[line] {
            left -= ends[line]
            line += 1
        }
        let caret: Double = min(left, ends[line])
        let visible: [Word] = words.compactMap { word in
            if word.line < line { return word }
            guard word.line == line, word.x < caret else { return nil }
            return Word(line: word.line, x: word.x, width: min(word.width, caret - word.x))
        }
        return Fill(words: visible, caretLine: line, caretX: caret)
    }
}
