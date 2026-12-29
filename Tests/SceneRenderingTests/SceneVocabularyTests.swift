import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import SceneRendering

/// 场景的文字：坡度词按规格 10.6，旁白标签无论参数如何都不出现数字（规格 10.6「无数字原则」）。两种语言（阶段 5 copy-en）。
@Suite("场景文字")
struct SceneVocabularyTests {

    @Test("The four kinds of slope (D-UI-24): 下坡 / 平地 / 上坡 / 很陡的坡; Downhill / Flat / Uphill / Very steep")
    func slopeWords() {
        #expect(SlopeTier.allCases.map { SceneVocabulary.slopeWord($0, language: .zhHans) } == ["下坡", "平地", "上坡", "很陡的坡"])
        #expect(SlopeTier.allCases.map { SceneVocabulary.slopeWord($0, language: .en) } == ["Downhill", "Flat", "Uphill", "Very steep"])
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
            for: SceneSamples.parameters(slope: .care, weather: .cloudy, posture: .walking, sketch: [.dashedGround]), language: .zhHans
        )
        #expect(chinese.hasPrefix("上坡，多云，小人在走路") && chinese.hasSuffix("坡还没定"))
        let english = SceneVocabulary.accessibilityLabel(
            for: SceneSamples.parameters(slope: .care, weather: .cloudy, posture: .walking, sketch: [.dashedGround]), language: .en
        )
        // The app speaks of the hill, never of the slope (D-UI-25); "Slope not set yet" until later on 25 December 2026.
        #expect(english.hasPrefix("Uphill, Cloudy, Person walking") && english.hasSuffix("Hill not set yet"))
    }

    @Test("旁白：天空空白时不报天气")
    func emptySkyOmitsWeather() {
        for language in CopyLanguage.allCases {
            let label = SceneVocabulary.accessibilityLabel(for: SceneSamples.parameters(weather: .rain, sketch: [.emptySky]), language: language)
            #expect(!label.contains(SceneVocabulary.weatherWord(.rain, language: language)))
        }
    }

    @Test("自评五档：五个不同的读法，从拖着腿到精神抖擞，读法无数字，越界钳到两端（脸是 RatingFigureStrip 的记号，不在这里）")
    func selfRatingWords() {
        let words = (1...5).map { SceneVocabulary.selfRatingWord($0, language: .zhHans) }
        let english = (1...5).map { SceneVocabulary.selfRatingWord($0, language: .en) }
        #expect(Set(words).count == 5 && Set(english).count == 5)
        #expect(words.first == "拖着腿" && words.last == "精神抖擞")
        #expect(english.first == "Dragging" && english.last == "Full of energy")
        #expect((words + english).allSatisfy { $0.rangeOfCharacter(from: .decimalDigits) == nil })
        #expect(SceneVocabulary.selfRatingWord(-1, language: .en) == SceneVocabulary.selfRatingWord(1, language: .en))
        #expect(SceneVocabulary.selfRatingWord(9, language: .en) == SceneVocabulary.selfRatingWord(5, language: .en))
    }

    @Test("How do you feel: a scale of its own, from bad to great, and not the session's words for energy (D-UI-25)")
    func feelingWords() {
        #expect((1...5).map { SceneVocabulary.feelingWord($0, language: .en) } == ["Bad", "Not great", "Okay", "Good", "Great"])
        #expect((1...5).map { SceneVocabulary.feelingWord($0, language: .zhHans) } == ["很差", "不太好", "还行", "挺好", "很好"])
        for language in CopyLanguage.allCases {
            #expect(SceneVocabulary.feelingWord(-1, language: language) == SceneVocabulary.feelingWord(1, language: language))
            #expect(SceneVocabulary.feelingWord(9, language: language) == SceneVocabulary.feelingWord(5, language: language))
            // The ends are where the two scales part: tired is not the same as bad.
            #expect(SceneVocabulary.feelingWord(1, language: language) != SceneVocabulary.selfRatingWord(1, language: language))
            #expect(SceneVocabulary.feelingWord(5, language: language) != SceneVocabulary.selfRatingWord(5, language: language))
        }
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
        // The day's road, not a climb (D-UI-24: Go's road runs downhill).
        #expect([0.1, 0.5, 0.8].map { SceneVocabulary.positionWord($0, language: .en) } == ["just setting out", "halfway", "nearly there"])
        #expect([0.1, 0.5, 0.8].map { SceneVocabulary.positionWord($0, language: .zhHans) } == ["刚出发", "走到半路", "快到了"])
        #expect(SceneVocabulary.spiritWord(SceneConstants.Scene.SpiritByTier.care, language: .zhHans) == "精神头有点低")
        let english = SceneVocabulary.accessibilityLabel(
            for: SceneSamples.parameters(slope: .care, position: 0.8, weather: .cloudy, posture: .walking), language: .en
        )
        #expect(english.hasPrefix("Uphill, Cloudy, Person walking, nearly there, spirits a bit low"), "\(english)")
        let chinese = SceneVocabulary.accessibilityLabel(
            for: SceneSamples.parameters(slope: .recover, position: 0.1, weather: .rain, posture: .walking), language: .zhHans
        )
        #expect(chinese.hasPrefix("很陡的坡，下雨，小人在走路，刚出发，精神头很低"), "\(chinese)")
        let downhill = SceneVocabulary.accessibilityLabel(
            for: SceneSamples.parameters(slope: .go, position: 0.5, weather: .clear, posture: .walking), language: .en
        )
        #expect(downhill.hasPrefix("Downhill, Clear, Person walking, halfway"), "\(downhill)")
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
            #expect(sketch.contains(SceneVocabulary.spiritWord(SceneSamples.spirit(for: .steady), language: language)))
            let drawn = SceneVocabulary.accessibilityLabel(for: SceneSamples.parameters(position: 0, projectedPosition: nil), language: language)
            #expect(drawn.contains(SceneVocabulary.positionWord(0, language: language)), "\(drawn)")
        }
    }

    @Test("LP4 Step C: the spirit word follows the reading (unknown and line art never say steady); without one, the vector")
    func spiritWordFollowsReading() {
        let base = SceneSamples.parameters(slope: .recover, position: 0.5, weather: .clear, posture: .walking)
        func with(_ reading: SpiritReading?) -> SceneParameters {
            SceneParameters(
                slopeTier: base.slopeTier, position: base.position, projectedPosition: base.projectedPosition, weather: base.weather,
                body: base.body, spirit: reading?.spirit ?? base.spirit, posture: base.posture, keyframePhase: base.keyframePhase,
                sketch: base.sketch, figureOpacity: base.figureOpacity, subtitle: base.subtitle, ageLine: base.ageLine,
                sceneVersion: base.sceneVersion, spiritReading: reading
            )
        }
        for language in CopyLanguage.allCases {
            let steady = SceneVocabulary.spiritWord(SceneConstants.Scene.SpiritByTier.steady, language: language)
            let unknown = SceneVocabulary.spiritWord(for: with(SpiritReading(source: .unknown, noReport: .notReported)), language: language)
            #expect(unknown != steady)
            #expect(SceneVocabulary.spiritWord(for: with(.notAssessed), language: language) == unknown)
            let high = SceneVocabulary.spiritWord(for: with(SpiritReading(source: .predicted, band: .high)), language: language)
            #expect(high == SceneVocabulary.spiritWord(SceneConstants.Scene.SpiritByTier.go, language: language))
            #expect(SceneVocabulary.spiritWord(for: with(nil), language: language) == SceneVocabulary.spiritWord(base.spirit, language: language))
            for band in CurrentEnergyBand.allCases {
                #expect(SceneVocabulary.spiritWord(band, language: language) == SceneVocabulary.spiritWord(band.spirit, language: language))
            }
            // The steep slope with high spirits reads as both.
            let label = SceneVocabulary.accessibilityLabel(for: with(SpiritReading(source: .reported, band: .high, value: 5)), language: language)
            #expect(label.contains(high) && label.hasPrefix(SceneVocabulary.slopeWord(.recover, language: language)))
        }
        #expect(SceneVocabulary.spiritWord(for: with(.notAssessed), language: .en) == "spirits not known yet")
        #expect(SceneVocabulary.spiritWord(for: with(.notAssessed), language: .zhHans) == "精神头还不知道")
    }

    @Test("The daily age (phase 2): the label names the day's age after the spirit; none without a level")
    func labelNamesTheDaysAge() {
        let base = SceneSamples.parameters(slope: .steady, position: 0.5, weather: .clear, posture: .walking)
        func with(_ level: FigureAgeLevel?) -> SceneParameters {
            SceneParameters(
                slopeTier: base.slopeTier, position: base.position, projectedPosition: base.projectedPosition, weather: base.weather,
                body: base.body, spirit: base.spirit, posture: base.posture, keyframePhase: base.keyframePhase,
                sketch: base.sketch, figureOpacity: base.figureOpacity, subtitle: base.subtitle, ageLine: base.ageLine,
                sceneVersion: base.sceneVersion, spiritReading: base.spiritReading, figureAge: level
            )
        }
        // You today's words (D-UI-25, 25 December 2026); "a child's day" and "an old-timer's day" until then.
        #expect(SceneVocabulary.figureAgeWord(.child, language: .en) == "like a kid")
        #expect(SceneVocabulary.figureAgeWord(.middle, language: .en) == "like your usual self")
        #expect(SceneVocabulary.figureAgeWord(.old, language: .en) == "looking old")
        #expect(FigureAgeLevel.allCases.map { SceneVocabulary.figureAgeWord($0, language: .zhHans) }.sorted()
            == ["像个小孩", "和平常一样", "有点显老"].sorted())
        for language in CopyLanguage.allCases {
            let plain = SceneVocabulary.accessibilityLabel(for: with(nil), language: language)
            for level in FigureAgeLevel.allCases {
                let word = SceneVocabulary.figureAgeWord(level, language: language)
                #expect(!plain.contains(word))
                let label = SceneVocabulary.accessibilityLabel(for: with(level), language: language)
                let spirit = SceneVocabulary.spiritWord(for: with(level), language: language)
                #expect(label == plain.replacingOccurrences(of: spirit, with: spirit + (language == .en ? ", " : "，") + word))
            }
        }
    }

    @Test("A walk that stops now and then says so once, after the spirit and the age; never off the walk, never by default")
    func walkStopsLabel() {
        for language in CopyLanguage.allCases {
            let walking = SceneSamples.parameters(slope: .care, posture: .walking)
            let plain = SceneVocabulary.accessibilityLabel(for: walking, language: language)
            let stopping = SceneVocabulary.accessibilityLabel(for: walking, language: language, walkStops: true)
            let phrase = language == .en ? "stopping for a rest now and then" : "走一阵歇一会儿"
            let spirit = SceneVocabulary.spiritWord(for: walking, language: language)
            #expect(stopping == plain.replacingOccurrences(of: spirit, with: spirit + (language == .en ? ", " : "，") + phrase), "\(stopping)")
            #expect(!plain.contains(phrase))
            let standing = SceneSamples.parameters(slope: .care, posture: .standing)
            #expect(SceneVocabulary.accessibilityLabel(for: standing, language: language, walkStops: true)
                    == SceneVocabulary.accessibilityLabel(for: standing, language: language), "only a walk says it")
        }
        // Which walks stop (the packs): the reference walks on when fine and stops when tired; the older man always pauses.
        #expect(!FigurePoseSources.walkStops(SceneSamples.parameters(slope: .steady, posture: .walking)))
        #expect(FigurePoseSources.walkStops(SceneSamples.parameters(slope: .care, posture: .walking)))
        #expect(!FigurePoseSources.walkStops(SceneSamples.parameters(slope: .care, posture: .standing)))
        if let old = SceneFigureBody.bundled("old") {
            #expect(FigurePoseSources.walkStops(SceneSamples.parameters(slope: .steady, posture: .walking), body: old.body))
        }
    }

    @Test("词表目录：两种语言齐全、占位符配对、无数字、三张禁用表都不中")
    func catalog() {
        let catalog = SceneVocabulary.catalog
        #expect(CopyRules.translationIssues(catalog).isEmpty, "\(CopyRules.translationIssues(catalog))")
        // Five words for a session's energy and five for how the person feels, three places on the hill, four spirits and the one without
        // a reading, three body ages, six words that stand alone.
        #expect(catalog.count == SlopeTier.allCases.count + Weather.allCases.count + Posture.allCases.count + 5 + 5 + 3 + 4 + 1 + 3 + 6)
        #expect(Set(catalog.map(\.key)).count == catalog.count, "every key once")
        for entry in catalog {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(entry.key)")
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(entry.key)")
            }
        }
        #expect(SceneVocabulary.figureLabel(.reading, language: .zhHans) == "小人坐着读书")
        #expect(SceneVocabulary.figureLabel(.reading, language: .en) == "Person sitting and reading")
    }
}
