import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import SceneRendering

/// 场景的文字：坡度词按规格 10.6，旁白标签无论参数如何都不出现数字（规格 10.6「无数字原则」）。两种语言（阶段 5 copy-en）。
@Suite("场景文字")
struct SceneVocabularyTests {

    @Test("坡度词：平地 / 缓坡 / 上坡 / 陡坡；Flat / Gentle slope / Uphill / Steep")
    func slopeWords() {
        #expect(SlopeTier.allCases.map { SceneVocabulary.slopeWord($0, language: .zhHans) } == ["平地", "缓坡", "上坡", "陡坡"])
        #expect(SlopeTier.allCases.map { SceneVocabulary.slopeWord($0, language: .en) } == ["Flat", "Gentle slope", "Uphill", "Steep"])
    }

    @Test("旁白标签：两种语言 × 全部坡度 × 天气 × 姿态 × 线稿态组合都不含数字，以坡度词开头")
    func accessibilityLabelHasNoDigits() {
        let weathers: [Weather?] = Weather.allCases + [nil]
        let sketches: [SketchFlags] = [[], [.dashedGround], [.dashedGround, .emptySky], [.figureSketch, .lockedBody]]
        for language in CopyLanguage.allCases {
            for slope in SlopeTier.allCases {
                for weather in weathers {
                    for posture in Posture.allCases {
                        for sketch in sketches {
                            let label = SceneVocabulary.accessibilityLabel(
                                for: SceneSamples.parameters(slope: slope, weather: weather, posture: posture, sketch: sketch),
                                language: language
                            )
                            #expect(label.rangeOfCharacter(from: .decimalDigits) == nil, "\(label)")
                            #expect(label.hasPrefix(SceneVocabulary.slopeWord(slope, language: language)))
                        }
                    }
                }
            }
        }
        // 中文逐字与阶段 3 相同（「小人」接姿态、中文逗号）。
        let chinese = SceneVocabulary.accessibilityLabel(
            for: SceneSamples.parameters(slope: .uphill, weather: .cloudy, posture: .walking, sketch: [.dashedGround]), language: .zhHans
        )
        #expect(chinese.hasPrefix("上坡，多云，小人在走路") && chinese.hasSuffix("坡还没定"))
        let english = SceneVocabulary.accessibilityLabel(
            for: SceneSamples.parameters(slope: .uphill, weather: .cloudy, posture: .walking, sketch: [.dashedGround]), language: .en
        )
        #expect(english.hasPrefix("Uphill, Cloudy, Figure walking") && english.hasSuffix("Slope not set yet"))
    }

    @Test("旁白：天空空白时不报天气")
    func emptySkyOmitsWeather() {
        for language in CopyLanguage.allCases {
            let label = SceneVocabulary.accessibilityLabel(for: SceneSamples.parameters(weather: .rain, sketch: [.emptySky]), language: language)
            #expect(!label.contains(SceneVocabulary.weatherWord(.rain, language: language)))
        }
    }

    @Test("自评五档：五个不同的小人与读法，从拖着腿到精神抖擞，读法无数字，越界钳到两端")
    func selfRatingFacesAndWords() {
        let symbols = (1...5).map(SceneSymbols.selfRating)
        let words = (1...5).map { SceneVocabulary.selfRatingWord($0, language: .zhHans) }
        let english = (1...5).map { SceneVocabulary.selfRatingWord($0, language: .en) }
        #expect(Set(symbols).count == 5)
        #expect(Set(words).count == 5 && Set(english).count == 5)
        #expect(words.first == "拖着腿" && words.last == "精神抖擞")
        #expect(english.first == "Dragging" && english.last == "Full of energy")
        #expect((words + english).allSatisfy { $0.rangeOfCharacter(from: .decimalDigits) == nil })
        #expect(symbols.allSatisfy { $0.rangeOfCharacter(from: .decimalDigits) == nil }, "符号名里也不带数字（不是 number.circle 之类）")
        #expect(SceneSymbols.selfRating(0) == SceneSymbols.selfRating(1))
        #expect(SceneSymbols.selfRating(9) == SceneSymbols.selfRating(5))
        #expect(SceneVocabulary.selfRatingWord(-1, language: .en) == SceneVocabulary.selfRatingWord(1, language: .en))
    }

    @Test("词表目录：两种语言齐全、占位符配对、无数字、三张禁用表都不中")
    func catalog() {
        let catalog = SceneVocabulary.catalog
        #expect(CopyRules.translationIssues(catalog).isEmpty, "\(CopyRules.translationIssues(catalog))")
        #expect(catalog.count == SlopeTier.allCases.count + Weather.allCases.count + Posture.allCases.count + 5 + 5)
        for entry in catalog {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(entry.key)")
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(entry.key)")
            }
        }
        #expect(SceneVocabulary.figureLabel(.reading, language: .zhHans) == "小人坐着读书")
        #expect(SceneVocabulary.figureLabel(.reading, language: .en) == "Figure sitting and reading")
    }
}
