import Foundation
import Testing
import VitalsCore
@testable import WidgetCore

/// The diagnostic line of the Internal and Beta builds' drawn-figure widgets (the night of 18 November 2026; Roger: the widget
/// did not move on his phone, and nobody could ask him what it showed): what is drawn and why, the rendering mode and the flags,
/// in both languages; the motion test's line starts with "TEST".
@Suite("Drawn figure prototype: the diagnostic line")
struct DrawnFigureDiagnosticTests {

    typealias Environment = DrawnFigureMotion.Environment

    @Test("a loop that plays: its name and the rendering mode, in English and Chinese")
    func playing() {
        let line = DrawnFigureDiagnostic(subject: .prototype, decision: .play(.walk), environment: .homeScreen)
        #expect(line.line(.en) == "▶ walk loop · full colour")
        #expect(line.line(.zhHans) == "▶ 走路循环在播 · 全彩")
        let tinted = DrawnFigureDiagnostic(subject: .prototype, decision: .play(.seatedYawn), environment: Environment(rendering: .accented))
        #expect(tinted.line(.en) == "▶ seated yawn loop · tinted or clear")
        #expect(tinted.line(.zhHans) == "▶ 坐着打哈欠循环在播 · 着色或透明")
    }

    @Test("a still says why: Reduce Motion, Always-On, a loop not made yet, the table or its fonts missing; the rig's figure says its drawing is missing")
    func stills() {
        let cases: [(DrawnFigureMotion.Still, String, String)] = [
            (.reduceMotion, "■ still: Reduce Motion is on · full colour", "■ 静止：开了减弱动态效果 · 全彩"),
            (.noLoop(.seated), "■ still: seated has no loop yet · full colour", "■ 静止：坐着还没有循环 · 全彩"),
            (.noTable, "■ still: the loop table is missing · full colour", "■ 静止：缺循环表 · 全彩"),
            (.fontsMissing(.knees, count: 31), "■ still: 31 hands on knees loop font(s) not loaded · full colour", "■ 静止：扶膝喘气循环有 31 个字体没装上 · 全彩"),
            (.family, "■ still: no loop at this size · full colour", "■ 静止：这个尺寸不放循环 · 全彩"),
        ]
        for (reason, en, zh) in cases {
            let line = DrawnFigureDiagnostic(subject: .prototype, decision: .still(reason), environment: .homeScreen)
            #expect(line.line(.en) == en)
            #expect(line.line(.zhHans) == zh)
        }
        let dimmed = DrawnFigureDiagnostic(
            subject: .prototype, decision: .still(.luminanceReduced), environment: Environment(luminanceReduced: true)
        )
        #expect(dimmed.line(.en) == "■ still: Always-On, dimmed · full colour", "the reason is not said twice as a flag")
        let rig = DrawnFigureDiagnostic(subject: .prototype, decision: .play(.walk), environment: .homeScreen, stillMissing: true)
        #expect(rig.line(.en) == "■ rig figure: the drawing is missing · full colour")
        #expect(rig.line(.zhHans) == "■ 骨架小人：画读不出来 · 全彩")
    }

    @Test("the flags: Low Power, Reduce Motion where it did not stop the loop (the motion test), dimmed, StandBy; the motion test starts with TEST")
    func flagsAndTheMotionTest() {
        let everything = Environment(
            family: .systemSmall, rendering: .vibrant, luminanceReduced: true, reduceMotion: true, showsContainerBackground: false,
            lowPower: true
        )
        let test = DrawnFigureDiagnostic(subject: .motionTest, decision: .play(.walk), environment: everything)
        #expect(test.line(.en) == "TEST ▶ walk loop · one ink (vibrant) · Low Power on · Reduce Motion on · dimmed · StandBy")
        #expect(test.line(.zhHans) == "测试 ▶ 走路循环在播 · 单色 · 低电量模式 · 开了减弱动态效果 · 变暗 · 待机显示")
        let stopped = DrawnFigureDiagnostic(
            subject: .prototype, decision: .still(.reduceMotion), environment: Environment(reduceMotion: true, lowPower: true)
        )
        #expect(stopped.line(.en) == "■ still: Reduce Motion is on · full colour · Low Power on")
        // The rig's figure is the prototype's: the motion test draws no still.
        let testWithoutStill = DrawnFigureDiagnostic(subject: .motionTest, decision: .play(.walk), environment: .homeScreen, stillMissing: true)
        #expect(testWithoutStill.line(.en) == "TEST ▶ walk loop · full colour")
    }

    @Test("a placeholder entry says the prototype is not drawing the app's scene, and why; the motion test never says it")
    func placeholder() {
        let stale = DrawnFigureDiagnostic(subject: .prototype, decision: .play(.stand), environment: .homeScreen, placeholder: .stale)
        #expect(stale.line(.en) == "▶ stand loop · full colour · not the app's scene: it is out of date")
        #expect(stale.line(.zhHans) == "▶ 站立循环在播 · 全彩 · 不是 app 的画面：画面过期了")
        var lines: Set<String> = []
        for placeholder in SceneWidgetPlaceholder.allCases {
            let line = DrawnFigureDiagnostic(subject: .prototype, decision: .play(.stand), environment: .homeScreen, placeholder: placeholder)
            for language in CopyLanguage.allCases {
                lines.insert(line.line(language))
            }
        }
        #expect(lines.count == 2 * SceneWidgetPlaceholder.allCases.count, "each placeholder its own words in each language")
        let test = DrawnFigureDiagnostic(subject: .motionTest, decision: .play(.walk), environment: .homeScreen, placeholder: .noScene)
        #expect(test.line(.en) == "TEST ▶ walk loop · full colour")
    }

    @Test("a sequence that plays names itself, and says when it is assembled from the loops; a drawing whose sequence cannot play says why")
    func sequences() {
        let drawn = DrawnFigureDiagnostic(subject: .prototype, decision: .playSequence(.walkStopStretch), environment: .homeScreen)
        #expect(drawn.line(.en) == "▶ sequence: walk, stop, stretch · full colour")
        #expect(drawn.line(.zhHans) == "▶ 序列：走-停-伸懒腰 · 全彩")
        let assembled = DrawnFigureDiagnostic(
            subject: .motionTest, decision: .playSequence(.tiredYawn), environment: .homeScreen, assembledFromLoops: true
        )
        #expect(assembled.line(.en) == "TEST ▶ sequence: tired yawn (from loops) · full colour")
        #expect(assembled.line(.zhHans) == "测试 ▶ 序列：累了打哈欠（循环拼成） · 全彩")
        let fallback = DrawnFigureDiagnostic(
            subject: .prototype, decision: .play(.walk), environment: .homeScreen,
            sequenceMissing: .init(name: .walkStopStretch, availability: .fontsMissing(3))
        )
        #expect(fallback.line(.en) == "▶ walk loop · full colour · sequence walk, stop, stretch: 3 font(s) not loaded")
        #expect(fallback.line(.zhHans) == "▶ 走路循环在播 · 全彩 · 序列走-停-伸懒腰有 3 个字体没装上")
        let none = DrawnFigureDiagnostic(
            subject: .prototype, decision: .play(.stand), environment: .homeScreen,
            sequenceMissing: .init(name: .walkStopStretch, availability: .notInTable)
        )
        #expect(none.line(.en) == "▶ stand loop · full colour · no sequence walk, stop, stretch in the table")
    }

    @Test("every loop, sequence and rendering mode has words in both languages, all different")
    func words() {
        for language in CopyLanguage.allCases {
            let loops: [String] = DrawnFigureLoopName.allCases.map { DrawnFigureDiagnostic.word($0, language) }
            #expect(Set(loops).count == loops.count && !loops.contains(""), "\(language): \(loops)")
            let sequences: [String] = DrawnFigureSequenceName.allCases.map { DrawnFigureDiagnostic.word($0, language) }
            #expect(Set(sequences).count == sequences.count && !sequences.contains(""), "\(language): \(sequences)")
            let modes: [DrawnFigureMotion.Environment.Rendering] = [.fullColor, .accented, .vibrant]
            let words: [String] = modes.map { DrawnFigureDiagnostic.rendering($0, language) }
            #expect(Set(words).count == words.count && !words.contains(""), "\(language): \(words)")
        }
    }
}
