import AppCore
import AppPresentation
import Testing

/// 方法页的分章（`MethodsChapter`，Field Notebook 样稿 `p-meth`）：每个主题恰好在一章里、页上的顺序按章连续，记分卡与个人实验各在自己的章末，
/// 编号与样稿对得上。纯函数，云端探测包里编、跑。
///
/// Numbering: the mock's plus one since the daily age's section (§ 2, 11 November 2026) joined the picture chapter: § 10 the
/// scorecard, § 11 how body age is figured, § 23 the personal experiment (the mock's § 9, § 10 and § 22).
@Suite("方法页的分章 MethodsChapter")
struct MethodsChapterTests {

    /// 各章的项接起来（页上的顺序）。
    static var pageEntries: [MethodsChapter.Entry] {
        MethodsChapter.allCases.flatMap(\.entries)
    }

    @Test("页上的顺序：每个主题恰好一次，按章连续（新加主题漏写 pageOrder 就红）")
    func pageOrderCoversEveryTopicOnce() {
        #expect(MethodsChapter.pageOrder.count == MethodsTopic.allCases.count)
        #expect(Set(MethodsChapter.pageOrder) == Set(MethodsTopic.allCases))
        let chapters: [MethodsChapter] = MethodsChapter.pageOrder.map { MethodsChapter.chapter(of: $0) }
        var seen: [MethodsChapter] = []
        for chapter in chapters where seen.last != chapter {
            #expect(!seen.contains(chapter), "\(chapter) 的主题在页上不连续")
            seen.append(chapter)
        }
        #expect(seen == MethodsChapter.allCases, "章的顺序：画面、坡度、天气、身体年龄、今天的路、专注")
    }

    @Test("记分卡接在天气一章末尾（紧跟精神预报一节），个人实验接在专注一章末尾（紧跟个人实验能看出多少）")
    func resultsCloseTheirChapters() {
        #expect(MethodsChapter.weather.entries == [.topic(.forecastModel), .forecastScorecard])
        #expect(MethodsChapter.focus.entries == [.topic(.experimentPower), .experiment])
        #expect(Self.pageEntries.filter { $0 == .forecastScorecard }.count == 1)
        #expect(Self.pageEntries.filter { $0 == .experiment }.count == 1)
        for chapter in MethodsChapter.allCases {
            #expect(!chapter.entries.isEmpty, "\(chapter) 一章至少一项")
        }
    }

    /// The mock's numbering plus one since the daily age's section (§ 2, 11 November 2026) joined the picture chapter.
    @Test("Numbering: § 2 the figure's age, § 10 the scorecard, § 11 how body age is figured, § 23 the personal experiment; 23 sections")
    func numbersMatchTheMock() {
        let entries = Self.pageEntries
        #expect(entries.count == 23)
        #expect(entries.firstIndex(of: .topic(.figureAge)).map { $0 + 1 } == 2)
        #expect(entries.firstIndex(of: .forecastScorecard).map { $0 + 1 } == 10)
        #expect(entries.firstIndex(of: .topic(.howBodyAgeIsFigured)).map { $0 + 1 } == 11)
        #expect(entries.firstIndex(of: .experiment).map { $0 + 1 } == 23)
        #expect(entries.first == .topic(.readingTheScene))
    }
}
