// SceneView —— 山坡小人场景的唯一对外入口（规格 10.1 / 10.2 / 10.6）。
//
// 调用方（Task 14 widget、Task 15 app 屏）只写：
//
//     SceneView(parameters: entry.parameters, context: .widget(.systemSmall, focusTimer: timer))
//     SceneView(parameters: parameters, context: .appScreen(focusTimer: timer))
//
// 内部经 `SceneRendererRegistry` 选一个 `SceneRenderer` 实现来画：`WatercolorRenderer` since 24 October 2026 (D-UI-13, the
// illustrator's figure and watercolor sky and hill), `PlaceholderRenderer`（SF Symbols + 几何线条）as its fallback.
//
// 替换点只在 `SceneRendererRegistry.swift`；本文件、`SceneRenderContext` 与所有调用方一行不改。
//
// 本视图从环境取三样东西：`colorScheme`（深浅两套 `SceneTheme`）、`accessibilityReduceMotion`（开启时不动）与
// `copyLanguage`（旁白的语言，阶段 5 copy-en；app 与 widget 在根视图注入）。
// On the app screen the figure's clock (`SceneAnimationClock`) holds its frame while the app is not active, while the host sets
// `sceneAnimationPaused` (Home under a full-height sheet) and while the figure is scrolled out of sight; it walks on from the clock's
// time after.
// 画面上不出现任何数字；字幕行与点小人出现的年龄行由调用方叠在场景外（`.sceneFigureOverlay` 给出小人的位置）。

import FigureRig
import SceneEngine
import SwiftUI
import VitalsCore

public struct SceneView: View {
    private let parameters: SceneParameters
    private let context: SceneRenderContext

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.copyLanguage) private var language
    /// Low Power Mode and heat (`SceneEnergy`): critically hot, the still, as under Reduce Motion.
    @Environment(\.sceneEnergy) private var energy
    /// The body drawn (nil: the reference), whose pack says whether the walk stops (`walkStops`).
    @Environment(\.sceneFigureBody) private var sceneFigureBody
    @Environment(\.scenePictureActions) private var pictureActions

    public init(parameters: SceneParameters, context: SceneRenderContext) {
        self.parameters = parameters
        self.context = context
    }

    public var body: some View {
        SceneRendererRegistry.scene(
            for: parameters,
            in: context.resolved(reduceMotion: reduceMotion, energy: energy),
            theme: SceneTheme.resolve(colorScheme)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SceneVocabulary.accessibilityLabel(for: parameters, language: language, walkStops: walkStops)))
        .pictureActions(pictureActions)
        // 分层叠画时只让含背景的那一层发声，免得旁白把同一张画读两遍。
        .accessibilityHidden(!context.layers.contains(.backdrop))
    }

    /// Whether the moving figure stops now and then on its walk, for VoiceOver (`SceneVocabulary.accessibilityLabel(for:language:walkStops:)`):
    /// only where the figure moves (not a widget's still, Reduce Motion or critical heat), never during a focus session's walk
    /// (which moves the figure along the road without a stop), and only when the body's pack stops on this walk.
    private var walkStops: Bool {
        let resolved: SceneRenderContext = context.resolved(reduceMotion: reduceMotion, energy: energy)
        guard resolved.animatesLimbs, resolved.focusTimer?.travel == nil else { return false }
        let body: FigureBody = sceneFigureBody.flatMap { $0.isComplete ? $0.body : nil } ?? .reference
        return FigurePoseSources.walkStops(parameters, body: body)
    }
}
