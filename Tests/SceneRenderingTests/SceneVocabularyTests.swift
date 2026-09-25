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

    @Test("场景旁白：加位置与精神头词后两种语言各档齐全、无数字、过禁用表；位置三档按 1/3、2/3 分，精神头按四档")
    func positionAndSpiritWords() {
        for language in CopyLanguage.allCases {
            let positions = [0, 0.2, 0.34, 0.5, 0.7, 1].map { SceneVocabulary.positionWord($0, language: language) }
            #expect(positions[0] == positions[1] && positions[2] == positions[3] && positions[4] == positions[5])
            #expect(Set(positions).count == 3, "\(positions)")
            #expect(SceneVocabulary.positionWord(-0.5, language: language) == positions[0], "越界钳到起点一档")
            #expect(SceneVocabulary.positionWord(1.5, language: language) == positions[5], "越界钳到坡顶一档")
            let tiers = [
                SceneConstants.Scene.SpiritByTier.go, SceneConstants.Scene.SpiritByTier.steady,
                SceneConstants.Scene.SpiritByTier.care, SceneConstants.Scene.SpiritByTier.recover,
            ]
            let spirits = tiers.map { SceneVocabulary.spiritWord($0, language: language) }
            #expect(Set(spirits).count == 4, "\(spirits)")
            for word in positions + spirits {
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(word), "\(word)")
                #expect(CopyRules.forbiddenHits(in: word, language: language, lists: CopyRules.allLists).isEmpty, "\(word)")
            }
        }
        #expect(SceneVocabulary.positionWord(0.5, language: .en) == "halfway up")
        #expect(SceneVocabulary.spiritWord(SceneConstants.Scene.SpiritByTier.care, language: .zhHans) == "精神头有点低")
        let english = SceneVocabulary.accessibilityLabel(
            for: SceneSamples.parameters(slope: .uphill, position: 0.8, weather: .cloudy, posture: .walking), language: .en
        )
        #expect(english.hasPrefix("Uphill, Cloudy, Figure walking, near the top, spirits a bit low"), "\(english)")
        let chinese = SceneVocabulary.accessibilityLabel(
            for: SceneSamples.parameters(slope: .steep, position: 0.1, weather: .rain, posture: .walking), language: .zhHans
        )
        #expect(chinese.hasPrefix("陡坡，下雨，小人在走路，刚出发，精神头很低"), "\(chinese)")
    }

    @Test("场景旁白：线稿态时不读位置档（位置停在起点不是数据），精神头照读")
    func sketchSkipsPosition() {
        for language in CopyLanguage.allCases {
            let sketch = SceneVocabulary.accessibilityLabel(
                for: SceneSamples.parameters(position: 0, projectedPosition: nil, sketch: [.figureSketch]), language: language
            )
            for position in [0, 0.5, 1.0] {
                #expect(!sketch.contains(SceneVocabulary.positionWord(position, language: language)), "\(sketch)")
            }
            #expect(sketch.contains(SceneVocabulary.spiritWord(SceneSamples.spirit(for: .gentle), language: language)))
            let drawn = SceneVocabulary.accessibilityLabel(for: SceneSamples.parameters(position: 0, projectedPosition: nil), language: language)
            #expect(drawn.contains(SceneVocabulary.positionWord(0, language: language)), "\(drawn)")
        }
    }

    @Test("词表目录：两种语言齐全、占位符配对、无数字、三张禁用表都不中")
    func catalog() {
        let catalog = SceneVocabulary.catalog
        #expect(CopyRules.translationIssues(catalog).isEmpty, "\(CopyRules.translationIssues(catalog))")
        #expect(catalog.count == SlopeTier.allCases.count + Weather.allCases.count + Posture.allCases.count + 5 + 3 + 4 + 5)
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
