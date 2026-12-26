import FocusSession
import Foundation
import SceneEngine
import SceneRendering
import Testing
import VitalsCore
@testable import WidgetCore

/// 条目上叠在场景外的东西：字幕位置那一行、按钮、占位线稿、会话行、年龄行标志。
@Suite("组件条目的附件")
struct SceneWidgetEntryTests {

    private func entry(
        subtitle: String = "", ageLine: String = "比实际 −3 岁 (35–39)", showsAgeLine: Bool = false,
        placeholder: SceneWidgetPlaceholder? = nil
    ) -> SceneWidgetEntry {
        SceneWidgetEntry(
            date: Fixture.at(hour: 10), parameters: Fixture.base(ageLine: ageLine, subtitle: subtitle),
            showsAgeLine: showsAgeLine, focusActive: false, focusTimer: nil, placeholder: placeholder
        )
    }

    @Test("字幕按家族截断：≤ 上限原样，超出截到上限（含省略号）；上限 ≤ 0 给空")
    func truncation() {
        let limit = SceneConstants.Scene.Subtitle.maxSmall(.zhHans)
        let long = "等待 WHOOP 打分之后再出门走走吧，今天坡有点陡"
        let truncated = SceneWidgetCaption.truncated(long, to: limit)
        #expect(truncated.count == limit)
        #expect(truncated.hasSuffix("…"))
        #expect(SceneWidgetCaption.truncated("等待 WHOOP 打分", to: limit) == "等待 WHOOP 打分")
        #expect(SceneWidgetCaption.truncated(long, to: SceneConstants.Scene.Subtitle.maxMedium(.zhHans)).count == SceneConstants.Scene.Subtitle.maxMedium(.zhHans))
        // 按语言的截断上限（阶段 5 copy-en，裁定 R-P5-A1）：中文 12 / 20 字，英文 22 / 36 字符。
        #expect(SceneConstants.Scene.Subtitle.maxSmall(.zhHans) == 12 && SceneConstants.Scene.Subtitle.maxMedium(.zhHans) == 20)
        #expect(SceneConstants.Scene.Subtitle.maxSmall(.en) == 22 && SceneConstants.Scene.Subtitle.maxMedium(.en) == 36)
        let english = "Awaiting WHOOP score before a walk, the slope is steep today"
        #expect(SceneWidgetCaption.truncated(english, to: SceneConstants.Scene.Subtitle.maxSmall(.en)) == "Awaiting WHOOP score …")
        #expect(SceneWidgetCaption.truncated("Get to bed by 10:30 PM", to: SceneConstants.Scene.Subtitle.maxSmall(.en)) == "Get to bed by 10:30 PM")
        #expect(SceneWidgetCaption.truncated(long, to: 0).isEmpty)
    }

    @Test("字幕位置的一行：年龄行 > 占位句 > 字幕；空字幕不占行；年龄行与字幕加隐私遮罩，占位句不加")
    func captionPrecedence() {
        #expect(entry().caption(maxSubtitleCharacters: 12, language: .zhHans) == nil)
        let subtitle = entry(subtitle: "需要重新连接 WHOOP").caption(maxSubtitleCharacters: 12, language: .zhHans)
        #expect(subtitle == .subtitle("需要重新连接 WHOOP"))
        #expect(subtitle?.isPrivacySensitive == true)

        let age = entry(subtitle: "需要重新连接 WHOOP", showsAgeLine: true).caption(maxSubtitleCharacters: 12, language: .zhHans)
        #expect(age == .ageLine("比实际 −3 岁 (35–39)"), "年龄行不截断")
        #expect(age?.isPrivacySensitive == true)

        let placeholder = SceneWidgetEntry.placeholder(.noScene, at: Fixture.at(hour: 10)).caption(maxSubtitleCharacters: 12, language: .zhHans)
        #expect(placeholder == .placeholder("打开 Longroad"))
        let english = SceneWidgetEntry.placeholder(.needsAppUpdate, at: Fixture.at(hour: 10)).caption(maxSubtitleCharacters: 22, language: .en)
        #expect(english == .placeholder("Open Longroad to update"), "占位句按 widget 的语言，不截断")
        #expect(placeholder?.isPrivacySensitive == false)
    }

    /// 26 December 2026 (D-UI-31): no word stands on the widget in which he lives, and he himself is all there is to tap.
    @Test("A widget whose picture stands alone has no caption, no focus button and no age line to tap")
    func thePictureStandsAlone() {
        let plain = entry(subtitle: "Take a 25-min walk", showsAgeLine: true)
        #expect(plain.caption(maxSubtitleCharacters: 22, language: .en) != nil && plain.showsFocusButton && plain.allowsAgeLineTap)
        let alone = SceneWidgetEntry(
            date: plain.date, parameters: plain.parameters, showsAgeLine: true, focusActive: false, focusTimer: nil, placeholder: nil,
            spoken: "Take a 25-min walk"
        )
        #expect(alone.caption(maxSubtitleCharacters: 22, language: .en) == nil)
        #expect(!alone.showsFocusButton && !alone.allowsAgeLineTap)
    }

    @Test("锁定条目：占位原因 locked、没有按钮、不许点小人")
    func lockedEntry() {
        let now = Fixture.at(hour: 10)
        let entry = SceneWidgetEntry.locked(at: now)
        #expect(entry.placeholder == .locked)
        #expect(entry.isLocked)
        #expect(entry.date == now)
        #expect(entry.parameters == SceneWidgetPlaceholder.parameters, "线稿，绝不画上次的场景（R-P5-B6）")
        #expect(!entry.showsFocusButton)
        #expect(!entry.focusActive && entry.focusTimer == nil)
        #expect(!entry.allowsAgeLineTap)
        #expect(!entry.showsAgeLine)
        #expect(!SceneWidgetPlaceholder.locked.allowsFocusButton)

        // 即使调用方误传「会话在进行」，锁定条目也不带按钮。
        let forced = SceneWidgetEntry.placeholder(.locked, at: now, focusActive: true)
        #expect(forced == entry)
        #expect(!forced.showsFocusButton && !forced.focusActive)

        // 字幕位置是锁定句（不截断、不加隐私遮罩），句前一把锁；其余占位没有锁，也不算锁定。
        #expect(entry.caption(maxSubtitleCharacters: 1, language: .en) == .placeholder("Unlock in Longroad"))
        #expect(entry.caption(maxSubtitleCharacters: 1, language: .zhHans) == .placeholder("在 Longroad 里解锁"))
        #expect(entry.caption(maxSubtitleCharacters: 1, language: .en)?.isPrivacySensitive == false)
        #expect(SceneWidgetPlaceholder.locked.symbol == "lock.fill")
        for reason in SceneWidgetPlaceholder.allCases where reason != .locked {
            #expect(reason.symbol == nil, "\(reason)")
            #expect(!SceneWidgetEntry.placeholder(reason, at: now).isLocked, "\(reason)")
        }
        #expect(!SceneWidgetEntry.gallery(at: now).isLocked)
    }

    @Test("占位：五种都画同一张线稿（坡虚线、天空空白、小人线稿停在起点、体型持平、站着），句子无数字；只有过期保留按钮")
    func placeholders() {
        let parameters = SceneWidgetPlaceholder.parameters
        #expect(parameters.sketch == [.dashedGround, .emptySky, .figureSketch, .lockedBody])
        #expect(parameters.slopeTier == .steady, "坡角取 Steady（规格 10.6）")
        #expect(parameters.position == 0)
        #expect(parameters.posture == .standing)
        #expect(parameters.body == .level)
        #expect(parameters.ageLine.isEmpty && parameters.subtitle.isEmpty)
        for reason in SceneWidgetPlaceholder.allCases {
            for language in CopyLanguage.allCases {
                #expect(!containsDigit(reason.message(language: language)), "\(reason.message(language: language))")
            }
            let entry = SceneWidgetEntry.placeholder(reason, at: Fixture.at(hour: 10), focusActive: true)
            #expect(entry.showsFocusButton == (reason == .stale))
            #expect(entry.focusActive == (reason == .stale), "读不到会话状态的占位不带会话")
            #expect(!entry.allowsAgeLineTap)
        }
        #expect(!SceneWidgetEntry.gallery(at: Fixture.at(hour: 10)).parameters.sketch.contains(.figureSketch))
    }

    @Test("会话行：进行中的读书 3 小时、运动 4 小时兜底；已结束或种类解不开按没有会话")
    func focusFromRow() throws {
        let start = Fixture.at(hour: 10)
        let reading = try #require(SceneWidgetFocus(Fixture.focusRow(kind: .reading, start: start)))
        #expect(reading.timeoutDate == Fixture.at(hour: 13))
        #expect(reading.isActive(at: start))
        #expect(reading.isActive(at: Fixture.at(hour: 12.99)))
        #expect(!reading.isActive(at: Fixture.at(hour: 13)))

        let exercise = try #require(SceneWidgetFocus(Fixture.focusRow(kind: .exercise, start: start)))
        #expect(exercise.timeoutDate == Fixture.at(hour: 14))

        #expect(SceneWidgetFocus(Fixture.focusRow(start: start, end: Fixture.at(hour: 11))) == nil)
        var bad = Fixture.focusRow(start: start)
        bad.kind = "napping"
        #expect(SceneWidgetFocus(bad) == nil)
    }

    @Test("年龄行标志：写入「现在 + 3 秒」；没写过为 nil")
    func ageLineFlag() {
        let defaults = Fixture.makeDefaults()
        #expect(AgeLineFlag.until(in: defaults) == nil)
        let now = Fixture.at(hour: 10)
        AgeLineFlag.show(at: now, in: defaults)
        #expect(AgeLineFlag.until(in: defaults) == now.addingTimeInterval(SceneConstants.Scene.ageLineDuration))
    }

    @Test("深链只有一个，指向 app 屏")
    func deepLink() {
        #expect(WidgetCoreConstants.sceneURL?.absoluteString == "longroad://scene")
    }

    @Test("锁屏一行：天气符号 + 坡度词；坡面虚线说「坡还没定」、天空空白不给符号、占位只说打开；都无数字")
    func inlineLine() {
        let clear = SceneWidgetInline(entry: entry(), language: .zhHans)
        #expect(clear == SceneWidgetInline(entry: entry(), language: .zhHans))
        #expect(clear.symbol == SceneSymbols.weather(.clear))
        #expect(clear.text == "平地", "Steady draws flat ground (SceneEngine 3.14.0)")

        let dashed = SceneWidgetEntry(
            date: Fixture.at(hour: 10), parameters: SceneSamples.parameters(slope: .recover, weather: .rain, sketch: [.dashedGround]),
            showsAgeLine: false, focusActive: false, focusTimer: nil, placeholder: nil
        )
        #expect(SceneWidgetInline(entry: dashed, language: .zhHans).text == "坡还没定")
        #expect(SceneWidgetInline(entry: dashed, language: .zhHans).symbol == SceneSymbols.weather(.rain))

        let emptySky = SceneWidgetEntry(
            date: Fixture.at(hour: 10), parameters: SceneSamples.parameters(slope: .go, weather: .cloudy, sketch: [.dashedGround, .emptySky]),
            showsAgeLine: false, focusActive: false, focusTimer: nil, placeholder: nil
        )
        #expect(SceneWidgetInline(entry: emptySky, language: .zhHans).symbol == nil)

        let placeholder = SceneWidgetInline(entry: .placeholder(.noScene, at: Fixture.at(hour: 10)), language: .zhHans)
        #expect(placeholder == SceneWidgetInline(entry: .placeholder(.noScene, at: Fixture.at(hour: 11)), language: .zhHans))
        #expect(placeholder.symbol == nil && placeholder.text == "打开 Longroad")

        let locked = SceneWidgetInline(entry: .locked(at: Fixture.at(hour: 10)), language: .zhHans)
        #expect(locked.symbol == nil && locked.text == "在 Longroad 里解锁")

        for slope in SlopeTier.allCases {
            let line = SceneWidgetInline(entry: SceneWidgetEntry(
                date: Fixture.at(hour: 10), parameters: SceneSamples.parameters(slope: slope),
                showsAgeLine: false, focusActive: false, focusTimer: nil, placeholder: nil
            ), language: .zhHans)
            #expect(!containsDigit(line.text))
        }
    }
}
