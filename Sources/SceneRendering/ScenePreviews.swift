#if DEBUG
import SceneEngine
import SwiftUI

// 占位渲染器的 #Preview（Task 13）：四档坡度 × 三种天气、五种姿态 × 五档体型、线稿态、深色、各尺寸族、锁屏单色、专注中。
// 真美术替换渲染实现后这些预览原样可用——它们只经 `SceneView` 调用。

#Preview("坡度 × 天气 · 浅色") {
    ScenePreviewGallery.slopeWeatherGrid()
}

#Preview("坡度 × 天气 · 深色") {
    ScenePreviewGallery.slopeWeatherGrid()
        .environment(\.colorScheme, .dark)
        .background(Color.black)
}

#Preview("五种姿态 × 五档体型") {
    ScrollView {
        VStack(alignment: .leading, spacing: 12) {
            // 包还要在 macOS 15 上跑测试，`ForEach(x.enumerated())` 要 macOS 26，这里按下标取。
            ForEach(Posture.allCases.indices, id: \.self) { index in
                let posture = Posture.allCases[index]
                let slope = SlopeTier.allCases[index % SlopeTier.allCases.count]
                ScenePreviewCell(
                    title: "\(SceneVocabulary.postureWord(posture, language: .zhHans)) · \(SceneVocabulary.slopeWord(slope, language: .zhHans))",
                    parameters: SceneSamples.parameters(slope: slope, position: 0.55, bodyTier: index, posture: posture),
                    context: .widget(.systemMedium)
                )
            }
        }
        .padding()
    }
}

#Preview("线稿态 · 浅深") {
    ScrollView {
        HStack(alignment: .top, spacing: 16) {
            ScenePreviewGallery.sketchColumn()
            ScenePreviewGallery.sketchColumn()
                .environment(\.colorScheme, .dark)
                .padding(8)
                .background(Color.black, in: .rect(cornerRadius: 12))
        }
        .padding()
    }
}

#Preview("各尺寸族 · 浅深") {
    ScrollView {
        HStack(alignment: .top, spacing: 16) {
            ScenePreviewGallery.canvasColumn()
            ScenePreviewGallery.canvasColumn()
                .environment(\.colorScheme, .dark)
                .padding(8)
                .background(Color.black, in: .rect(cornerRadius: 12))
        }
        .padding()
    }
}

#Preview("锁屏单色 · 分层叠画") {
    VStack(alignment: .leading, spacing: 12) {
        ForEach(Weather.allCases, id: \.self) { weather in
            HStack(spacing: 12) {
                ScenePreviewCell(
                    title: SceneVocabulary.weatherWord(weather, language: .zhHans),
                    parameters: SceneSamples.parameters(slope: .uphill, weather: weather, posture: .standing),
                    context: .widget(.accessoryRectangular)
                )
                ScenePreviewCell(
                    title: "",
                    parameters: SceneSamples.parameters(slope: .uphill, weather: weather, posture: .standing),
                    context: .widget(.accessoryCircular)
                )
            }
        }
        // 着色模式：背景层与小人层分开画（widget 给小人层加 .widgetAccentable()），叠起来是同一张画。
        let layered = SceneSamples.parameters(slope: .steep, posture: .walking)
        ZStack {
            SceneView(parameters: layered, context: .widget(.systemSmall, monochrome: true, layers: .backdrop))
            SceneView(parameters: layered, context: .widget(.systemSmall, monochrome: true, layers: .figure))
        }
        .frame(width: SceneCanvas.systemSmall.referenceSize.width, height: SceneCanvas.systemSmall.referenceSize.height)
        .clipShape(.rect(cornerRadius: 22))
    }
    .padding()
    .environment(\.colorScheme, .dark)
    .background(Color(white: 0.12))
}

#Preview("专注中 · 组件") {
    let now = Date.now
    let reading = SceneFocusTimer(kind: .reading, interval: now.addingTimeInterval(-600)...now.addingTimeInterval(1_800), travel: nil)
    let walking = SceneFocusTimer(
        kind: .walking,
        interval: now.addingTimeInterval(-60)...now.addingTimeInterval(240),
        travel: SceneFocusTimer.Travel(interval: now.addingTimeInterval(-60)...now.addingTimeInterval(240), from: 0.4, to: 0.47)
    )
    return VStack(alignment: .leading, spacing: 12) {
        ScenePreviewCell(
            title: "读段：倒计时细线",
            parameters: SceneSamples.parameters(position: 0.4, projectedPosition: nil, posture: .reading),
            context: .widget(.systemSmall, focusTimer: reading)
        )
        ScenePreviewCell(
            title: "走动段：细线随时间变长，小人等条目切换再跳",
            parameters: SceneSamples.parameters(position: 0.4, projectedPosition: nil, posture: .walking),
            context: .widget(.systemMedium, focusTimer: walking)
        )
        ScenePreviewCell(
            title: "锁屏矩形",
            parameters: SceneSamples.parameters(position: 0.4, projectedPosition: nil, posture: .walking),
            context: .widget(.accessoryRectangular, focusTimer: walking)
        )
    }
    .padding()
}

#Preview("专注中 · app 满屏") {
    let now = Date.now
    // 预览里把一段走动压到 20 秒、位移放大，好看出小人沿坡线连续前移；真实会话是 5–10 分钟、几 pt。
    let walking = SceneFocusTimer(
        kind: .walking,
        interval: now...now.addingTimeInterval(20),
        travel: SceneFocusTimer.Travel(interval: now...now.addingTimeInterval(20), from: 0.2, to: 0.8)
    )
    return TimelineView(.animation) { timeline in
        // 相位公式归 Task 15（基准频率 × 步频倍率）；这里按 1 Hz 只为看出起伏。
        let phase = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1)
        SceneView(
            parameters: SceneSamples.parameters(slope: .uphill, position: 0.2, projectedPosition: 0.85, posture: .walking, keyframePhase: phase),
            context: .appScreen(focusTimer: walking)
        )
    }
    .ignoresSafeArea()
}

#endif
