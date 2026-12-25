import AppPresentation
import Foundation
import Insights
import SceneEngine
import Testing
import TestSupport
import VitalsCore

/// The key row's cells: what each names, when, and in which word (D-UI-25, 25 December 2026; the plan's 3.3 and 3.10 a), and that the
/// words fit their column on every phone.
struct SceneKeyCellTests {

    struct Case: Sendable, CustomTestStringConvertible {
        let state: String
        let cell: SceneKeyCell
        let label: String
        let value: String
        let chinese: String

        var testDescription: String { state }
    }

    static func sky(_ weather: Weather?, spirit: SpiritReadout.State = .waiting) -> SceneKeyCell {
        let state = WeatherReadout.make(
            snapshot: ReadoutFixtures.snapshot(weather: weather, sketch: weather == nil ? [.emptySky] : []), at: ReadoutFixtures.now
        )
        let answer = SceneAnswer.sky(state, spirit: spirit, at: ReadoutFixtures.now, calendar: .current)
        return SceneKeyCell.sky(state, spirit: spirit, answer: answer)
    }

    /// The person's own answer, drawn at `band`: the answer's own, but on a day of strain.
    static func said(_ value: Int, _ band: SpiritBand, heldBack: Bool = false) -> SpiritReadout.State {
        .reading(SpiritReadout(band: band, source: .reported(value: value, observedAt: ReadoutFixtures.now), until: nil, heldBack: heldBack))
    }

    static func hill(_ tier: StatusTier?) -> SceneKeyCell {
        let state = SlopeReadout.make(
            report: tier.map { ReadoutFixtures.report(tier: $0) }, sceneIsDashed: tier == nil, firstRun: false
        )
        return SceneKeyCell.hill(state, answer: SceneAnswer.hill(state, percent: nil))
    }

    static func hill(waiting wait: SlopeReadout.Wait) -> SceneKeyCell {
        SceneKeyCell.hill(.waiting(wait), answer: SceneAnswer.hill(.waiting(wait), percent: nil))
    }

    static func you(_ level: FigureAgeLevel, _ reason: DailyFigureAge.Reason) -> SceneKeyCell {
        let state = FigureAgeReadout.State.reading(FigureAgeReadout(level: level, reason: reason))
        return SceneKeyCell.you(state, answer: SceneAnswer.you(state, sleep: nil))
    }

    static let cases: [Case] = [
        Case(state: "clear", cell: sky(.clear), label: "Energy now", value: "High", chinese: "现在的精力 充足"),
        Case(state: "cloudy", cell: sky(.cloudy), label: "Energy now", value: "Medium", chinese: "现在的精力 一般"),
        Case(state: "rain", cell: sky(.rain), label: "Energy now", value: "Low", chinese: "现在的精力 偏低"),
        Case(state: "no sky", cell: sky(nil), label: "Energy now", value: "Waiting", chinese: "现在的精力 等数据"),
        // No forecast, but the person said how they are: their word, as on the card in Details.
        Case(state: "no sky, said 5", cell: sky(nil, spirit: said(5, .high)), label: "Energy now", value: "High", chinese: "现在的精力 充足"),
        Case(state: "no sky, said 3", cell: sky(nil, spirit: said(3, .steady)), label: "Energy now", value: "Medium", chinese: "现在的精力 一般"),
        Case(state: "no sky, said 1", cell: sky(nil, spirit: said(1, .drained)), label: "Energy now", value: "Low", chinese: "现在的精力 偏低"),
        Case(
            state: "no sky, said 5 on a day of strain", cell: sky(nil, spirit: said(5, .steady, heldBack: true)), label: "Energy now",
            value: "Medium", chinese: "现在的精力 一般"
        ),
        Case(
            state: "no sky, and the answer has run out", cell: sky(nil, spirit: .unknown(lastAnswerAt: ReadoutFixtures.now)),
            label: "Energy now", value: "Waiting", chinese: "现在的精力 等数据"
        ),
        Case(state: "rain, said 5", cell: sky(.rain, spirit: said(5, .high)), label: "Energy now", value: "Low", chinese: "现在的精力 偏低"),
        Case(state: "Good", cell: hill(.go), label: "7-night recovery", value: "Good", chinese: "近 7 晚恢复 很好"),
        Case(state: "Normal", cell: hill(.steady), label: "7-night recovery", value: "Normal", chinese: "近 7 晚恢复 正常"),
        Case(state: "Low", cell: hill(.care), label: "7-night recovery", value: "Low", chinese: "近 7 晚恢复 偏低"),
        Case(state: "Very low", cell: hill(.recover), label: "7-night recovery", value: "Very low", chinese: "近 7 晚恢复 很低"),
        // A dashed road: "Waiting" only while last night is on its way. In the first weeks and on a trip nothing is.
        Case(state: "dashed", cell: hill(nil), label: "7-night recovery", value: "Waiting", chinese: "近 7 晚恢复 等数据"),
        Case(state: "first night", cell: hill(waiting: .firstData), label: "7-night recovery", value: "Learning", chinese: "近 7 晚恢复 了解中"),
        Case(
            state: "no usual yet", cell: hill(waiting: .notAssessed(.bandNotEstablished)), label: "7-night recovery", value: "Learning",
            chinese: "近 7 晚恢复 了解中"
        ),
        Case(
            state: "travelling", cell: hill(waiting: .notAssessed(.travelNotAssessed)), label: "7-night recovery", value: "No reading",
            chinese: "近 7 晚恢复 没有读数"
        ),
        Case(state: "child, slept", cell: you(.child, .sleepLength), label: "Last night", value: "Slept more", chinese: "昨晚 睡得多"),
        Case(state: "child, heart", cell: you(.child, .nightHeart), label: "Last night", value: "Good rest", chinese: "昨晚 歇得好"),
        Case(state: "child, moved", cell: you(.child, .movement), label: "Yesterday", value: "Moved more", chinese: "昨天 动得多"),
        Case(state: "child", cell: you(.child, .usual), label: "Last night", value: "A bit better", chinese: "昨晚 比平常好"),
        Case(state: "middle", cell: you(.middle, .usual), label: "Last night", value: "As usual", chinese: "昨晚 和平常一样"),
        Case(state: "travel", cell: you(.middle, .travel), label: "Today", value: "Travelling", chinese: "今天 在路上"),
        Case(state: "old, slept", cell: you(.old, .sleepLength), label: "Last night", value: "Slept less", chinese: "昨晚 睡得少"),
        Case(state: "old, heart", cell: you(.old, .nightHeart), label: "Last night", value: "Poor rest", chinese: "昨晚 没歇好"),
        Case(state: "old, late", cell: you(.old, .lateBedtime), label: "Last night", value: "Late to bed", chinese: "昨晚 睡得晚"),
        Case(state: "old, moved", cell: you(.old, .movement), label: "Yesterday", value: "Moved less", chinese: "昨天 动得少"),
        Case(state: "old, strain", cell: you(.old, .strain), label: "This week", value: "Hard nights", chinese: "这几晚 没歇好"),
        Case(state: "old, unwell", cell: you(.old, .unwell), label: "Today", value: "Unwell", chinese: "今天 身体不适"),
        Case(state: "old", cell: you(.old, .usual), label: "Last night", value: "A bit worse", chinese: "昨晚 比平常差"),
        Case(
            state: "no level", cell: SceneKeyCell.you(.waiting, answer: SceneAnswer.you(.waiting, sleep: nil)), label: "Last night",
            value: "Waiting", chinese: "昨晚 等数据"
        ),
    ]

    @Test("Each cell names the time it speaks of and the reading, in both languages", arguments: cases)
    func words(_ one: Case) {
        let text = CatalogText.shared
        #expect(text.words(one.cell.label, .english) == one.label)
        #expect(text.words(one.cell.value, .english) == one.value)
        #expect(text.words(one.cell.label, .chinese) + " " + text.words(one.cell.value, .chinese) == one.chinese)
    }

    /// Until later on 25 December 2026 the person's cell was called "Last night" on every day, over "You moved more yesterday" too.
    @Test("VoiceOver and Voice Control call the cells Energy, Recovery and You today, whatever they read", arguments: cases)
    func spokenNames(_ one: Case) {
        let (english, chinese): (String, String) = switch one.cell.id {
        case .sky: ("Energy", "精力")
        case .hill: ("Recovery", "恢复")
        case .you: ("You today", "今天的你")
        }
        #expect(CatalogText.shared.words(one.cell.spokenName, .english) == english)
        #expect(CatalogText.shared.words(one.cell.spokenName, .chinese) == chinese)
    }

    @Test("The mark is the piece of the picture the reading is drawn as; without a reading, none")
    func marks() {
        #expect(Self.sky(.rain).mark == .sky(.rain) && Self.sky(nil).mark == .sky(nil))
        #expect(Self.sky(nil, spirit: Self.said(5, .high)).mark == .sky(nil), "an answer does not paint the sky")
        #expect(Self.hill(.recover).mark == .road(.recover) && Self.hill(nil).mark == .road(nil))
        #expect(Self.hill(waiting: .notAssessed(.travelNotAssessed)).mark == .road(nil), "a dashed road, whatever it lacks")
        #expect(Self.you(.old, .strain).mark == .head(.old))
        #expect(SceneKeyCell.you(.waiting, answer: SceneAnswer.you(.waiting, sleep: nil)).mark == .head(nil))
        #expect(Self.cases.map(\.cell.id) == Self.cases.map(\.cell.answer.part))
    }

    // MARK: The fit

    /// The value's and the label's sizes at the default text size (`NotebookFont.emphasis`, `NotebookFont.caption`) and their growth
    /// from Large to the largest size that is no accessibility size (subheadline 15 → 21, caption 12 → 18).
    private static let textSizes: [(value: Double, label: Double)] = [(15, 12.5), (17, 12.5 * 14 / 12), (19, 12.5 * 16 / 12), (21, 12.5 * 18 / 12)]

    /// A cell on a phone `screen` wide: the foot card's content stands 24 pt inside each edge (`NotebookMetrics.actionStripContentInset`).
    private static func cell(_ screen: Double) -> Double {
        SceneKeyRowFit.cellWidth(row: screen - 48, cells: 3)
    }

    private static func face(_ name: String) throws -> FaceWidths {
        let root = (0..<4).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        return try #require(FaceWidths(contentsOf: root.appendingPathComponent("Shared/Fonts/\(name).ttf")))
    }

    @Test("Every word fits its column on every phone, at every text size, shrunk by no more than the row allows", arguments: [
        320.0, 375, 390, 402, 440,
    ])
    func fits(screen: Double) throws {
        let (medium, regular) = (try Self.face("AlegreyaSans-Medium"), try Self.face("AlegreyaSans-Regular"))
        let cell: Double = Self.cell(screen)
        for size in Self.textSizes {
            let room: Double = SceneKeyRowFit.textRoom(cell: cell, valueSize: size.value)
            for one in Self.cases {
                for language in CatalogText.Language.allCases {
                    let value: Double = medium.width(of: CatalogText.shared.words(one.cell.value, language), size: size.value)
                    let label: Double = regular.width(of: CatalogText.shared.words(one.cell.shortLabel ?? one.cell.label, language), size: size.label)
                    #expect(value * SceneKeyRowFit.smallestScale <= room, "\(one.state), \(language), \(size.value) pt: \(value) in \(room)")
                    #expect(label * SceneKeyRowFit.smallestScale <= room, "\(one.state), \(language), \(size.label) pt: \(label) in \(room)")
                }
            }
        }
    }

    @Test("At the default text size every phone keeps the marks, and from 375 pt nothing shrinks to speak of")
    func defaultSize() throws {
        let medium = try Self.face("AlegreyaSans-Medium")
        for screen in [320.0, 375, 390, 402, 440] {
            #expect(Self.cell(screen) >= SceneKeyRowFit.narrowestWithMark(valueSize: 15), "\(screen)")
        }
        let room: Double = SceneKeyRowFit.textRoom(cell: Self.cell(375), valueSize: 15)
        for one in Self.cases {
            #expect(medium.width(of: CatalogText.shared.words(one.cell.value, .english), size: 15) * 0.9 <= room, "\(one.state)")
        }
    }

    @Test("At the default text size \"7-night recovery\" stands whole from 402 pt and a tenth smaller from 375; \"Recovery\" below that")
    func nights() throws {
        let regular = try Self.face("AlegreyaSans-Regular")
        func room(_ screen: Double) -> Double { SceneKeyRowFit.textRoom(cell: Self.cell(screen), valueSize: 15) }
        let label: Double = regular.width(of: "7-night recovery", size: 12.5)
        #expect(label <= room(402) && label > room(393))
        let tight: Double = SceneKeyRowFit.tightLabelScale * 12.5
        #expect(tight >= 11, "small print, but no smaller")
        #expect(label * SceneKeyRowFit.tightLabelScale <= room(375) && label * SceneKeyRowFit.tightLabelScale > room(360))
        #expect(regular.width(of: "Recovery", size: 12.5) <= room(320))
    }
}
