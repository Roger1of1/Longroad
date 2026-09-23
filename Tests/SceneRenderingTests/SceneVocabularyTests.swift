import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// 场景的文字：坡度词按规格 10.6，旁白标签无论参数如何都不出现数字（规格 10.6「无数字原则」）。
@Suite("场景文字")
struct SceneVocabularyTests {

    @Test("坡度词：平地 / 缓坡 / 上坡 / 陡坡")
    func slopeWords() {
        #expect(SlopeTier.allCases.map(SceneVocabulary.slopeWord) == ["平地", "缓坡", "上坡", "陡坡"])
    }

    @Test("旁白标签：全部坡度 × 天气 × 姿态 × 线稿态组合都不含数字")
    func accessibilityLabelHasNoDigits() {
        let weathers: [Weather?] = Weather.allCases + [nil]
        let sketches: [SketchFlags] = [[], [.dashedGround], [.dashedGround, .emptySky], [.figureSketch, .lockedBody]]
        for slope in SlopeTier.allCases {
            for weather in weathers {
                for posture in Posture.allCases {
                    for sketch in sketches {
                        let label = SceneVocabulary.accessibilityLabel(
                            for: SceneSamples.parameters(slope: slope, weather: weather, posture: posture, sketch: sketch)
                        )
                        #expect(label.rangeOfCharacter(from: .decimalDigits) == nil, "\(label)")
                        #expect(label.hasPrefix(SceneVocabulary.slopeWord(slope)))
                    }
                }
            }
        }
    }

    @Test("旁白：天空空白时不报天气")
    func emptySkyOmitsWeather() {
        let label = SceneVocabulary.accessibilityLabel(for: SceneSamples.parameters(weather: .rain, sketch: [.emptySky]))
        #expect(!label.contains(SceneVocabulary.weatherWord(.rain)))
    }

    @Test("自评五档：五个不同的小人与读法，从拖着腿到精神抖擞，读法无数字，越界钳到两端")
    func selfRatingFacesAndWords() {
        let symbols = (1...5).map(SceneSymbols.selfRating)
        let words = (1...5).map(SceneVocabulary.selfRatingWord)
        #expect(Set(symbols).count == 5)
        #expect(Set(words).count == 5)
        #expect(words.first == "拖着腿" && words.last == "精神抖擞")
        #expect(words.allSatisfy { $0.rangeOfCharacter(from: .decimalDigits) == nil })
        #expect(symbols.allSatisfy { $0.rangeOfCharacter(from: .decimalDigits) == nil }, "符号名里也不带数字（不是 number.circle 之类）")
        #expect(SceneSymbols.selfRating(0) == SceneSymbols.selfRating(1))
        #expect(SceneSymbols.selfRating(9) == SceneSymbols.selfRating(5))
        #expect(SceneVocabulary.selfRatingWord(-1) == SceneVocabulary.selfRatingWord(1))
    }
}
