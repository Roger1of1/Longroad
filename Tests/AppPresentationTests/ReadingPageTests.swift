import Foundation
import Testing
@testable import AppPresentation

/// 读段的计时形状（A2：一页横线随时间写满，不出数字）。只用 Foundation：也在云端的探测包里编、跑（例外 E10）。
@Suite("会话条目：读段写满一页 ReadingPage")
struct ReadingPageTests {

    @Test("一页的字固定：同一种子逐个相同；第一行从 12 起；字都在各自的行里、不越过行尾；最后一行只到 62%")
    func layoutIsFixed() throws {
        #expect(ReadingPage.layout(seed: 11) == ReadingPage.words)
        #expect(ReadingPage.layout(seed: 12) != ReadingPage.words)
        let first = try #require(ReadingPage.words.first)
        #expect(first.line == 0 && first.x == 12)
        let textWidth = ReadingPage.width - 2 * ReadingPage.padding
        for word in ReadingPage.words {
            #expect((0..<ReadingPage.lineCount).contains(word.line))
            let end = word.line == ReadingPage.lineCount - 1 ? textWidth * 0.62 : textWidth
            #expect(word.x >= 0 && word.width > 2 && word.x + word.width <= end + 1e-9)
        }
        #expect(Set(ReadingPage.words.map(\.line)) == [0, 1, 2, 3], "四行都有字")
    }

    @Test("写到哪：0 一个字也没有、光标在第一行行首；1 全部写满、光标在最后一行行尾；中间按行依次铺")
    func fillEnds() throws {
        let empty = ReadingPage.fill(0)
        #expect(empty.words.isEmpty && empty.caretLine == 0 && empty.caretX == 0)

        let full = ReadingPage.fill(1)
        #expect(full.words == ReadingPage.words)
        let lastWord = try #require(ReadingPage.words.last)
        #expect(full.caretLine == ReadingPage.lineCount - 1 && abs(full.caretX - (lastWord.x + lastWord.width)) < 1e-9)

        let half = ReadingPage.fill(0.5)
        #expect(half.caretLine >= 1 && half.caretLine <= 2)
        #expect(half.words.allSatisfy { $0.line <= half.caretLine })
        #expect(ReadingPage.fill(.nan) == empty && ReadingPage.fill(-1) == empty && ReadingPage.fill(2) == full)
    }

    @Test("写满的字数随时间不减；截短的只有光标所在的那一个")
    func fillIsMonotone() {
        var previous = 0.0
        for step in 0...40 {
            let fill = ReadingPage.fill(Double(step) / 40)
            let written = fill.words.reduce(0) { $0 + $1.width }
            #expect(written + 1e-9 >= previous, "第 \(step) 步")
            previous = written
            let shortened = fill.words.filter { word in !ReadingPage.words.contains(word) }
            #expect(shortened.count <= 1)
            #expect(shortened.allSatisfy { $0.line == fill.caretLine })
        }
    }
}
