import Foundation
import SceneEngine
import Testing
@testable import SceneRendering
#if canImport(AppKit)
import AppKit
#endif

/// 占位小人：六个参数里的姿态、体型、精神头、线稿态与不透明度都要在画面上可分辨（占位表达，不代表成品）。
@Suite("占位小人")
struct PlaceholderFigureStyleTests {

    private static func style(
        posture: Posture = .walking,
        bodyTier: Int = 2,
        slope: SlopeTier = .gentle,
        sketch: SketchFlags = [],
        figureOpacity: Double = 1,
        phase: Double = 0,
        animates: Bool = false
    ) -> PlaceholderFigureStyle {
        PlaceholderFigureStyle(
            parameters: SceneSamples.parameters(
                slope: slope, bodyTier: bodyTier, posture: posture, keyframePhase: phase, sketch: sketch, figureOpacity: figureOpacity
            ),
            animatesLimbs: animates
        )
    }

    @Test("五种姿态五个不同符号；只有读书手里拿书")
    func postureSymbolsDistinct() {
        let symbols = Posture.allCases.map { Self.style(posture: $0).symbolName }
        #expect(Set(symbols).count == Posture.allCases.count)
        for posture in Posture.allCases {
            #expect((Self.style(posture: posture).heldSymbolName != nil) == (posture == .reading))
        }
    }

    #if canImport(AppKit)
    @Test("用到的 SF Symbols 都真实存在（宿主 macOS 15 的符号集是 iOS 26 的子集）")
    func symbolsExist() {
        let names = Posture.allCases.map(SceneTheme.Placeholder.figureSymbol)
            + Weather.allCases.map(SceneSymbols.weather)
            + [SceneTheme.Placeholder.bookSymbol, SceneTheme.Placeholder.backpackSymbol, SceneTheme.Placeholder.sparkSymbol]
            + (1...5).map(SceneSymbols.selfRating)
        for name in names {
            #expect(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil, "\(name) 不存在")
        }
        #expect(Set(Weather.allCases.map(SceneSymbols.weather)).count == Weather.allCases.count)
    }
    #endif

    @Test("体型五档：前倾与背包逐档变大，只有偏老二级拄杖；σ 只拉伸走与跑")
    func bodyTiers() {
        let tiers = (0...4).map { Self.style(bodyTier: $0) }
        #expect(tiers.map(\.leanDegrees) == tiers.map(\.leanDegrees).sorted())
        #expect(Set(tiers.map(\.leanDegrees)).count == 5)
        #expect(tiers.map(\.backpackScale) == tiers.map(\.backpackScale).sorted())
        #expect(tiers.map(\.showsCane) == [false, false, false, false, true])
        #expect(tiers.map(\.widthScale) == SceneConstants.Scene.Body.strideScale.map { CGFloat($0) })
        for posture in [Posture.standing, .reading, .resting] {
            #expect(Self.style(posture: posture, bodyTier: 0).widthScale == 1)
        }
    }

    @Test("精神头四档（随坡度同档）：高光与身高逐档降、前倾逐档增")
    func spiritTiers() {
        let styles = SlopeTier.allCases.map { Self.style(slope: $0) }
        let spark = styles.map(\.sparkOpacity)
        let height = styles.map(\.heightScale)
        let lean = styles.map(\.leanDegrees)
        #expect(spark == spark.sorted(by: >))
        #expect(height == height.sorted(by: >))
        #expect(lean == lean.sorted())
        #expect(Set(spark).count == 4 && Set(height).count == 4 && Set(lean).count == 4)
    }

    @Test("线稿态忽略区间不透明度、改用线稿淡度；非线稿按 figureOpacity")
    func sketchAndOpacity() {
        #expect(Self.style(figureOpacity: 0.7).layerOpacity == 0.7)
        #expect(Self.style(figureOpacity: 0.7).isSketch == false)
        let sketch = Self.style(sketch: [.figureSketch], figureOpacity: 0.7)
        #expect(sketch.isSketch)
        #expect(sketch.layerOpacity == SceneTheme.Placeholder.sketchFigureOpacity)
    }

    @Test("组件不动：相位不改画法；app 内走路随相位起伏、站着随相位呼吸")
    func animationOnlyWhenAllowed() {
        #expect(Self.style(phase: 0.25, animates: false) == Self.style(phase: 0, animates: false))
        let bob = Self.style(phase: 0.25, animates: true).bobOffset
        #expect(bob < 0)
        #expect(Self.style(phase: 0, animates: true).bobOffset == 0)
        let breathing = Self.style(posture: .standing, phase: 0.25, animates: true)
        #expect(breathing.bobOffset == 0)
        #expect(breathing.breathScale > 1)
    }
}
