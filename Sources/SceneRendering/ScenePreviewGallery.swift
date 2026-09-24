#if DEBUG
import SceneEngine
import SwiftUI

/// #Preview 里复用的几组画廊（只在 DEBUG 编译）。
@MainActor
enum ScenePreviewGallery {

    /// 4 × 3 网格：行 = 坡度，列 = 天气；精神头随坡度同档。
    static func slopeWeatherGrid() -> some View {
        ScrollView {
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                ForEach(SlopeTier.allCases, id: \.self) { slope in
                    GridRow {
                        ForEach(Weather.allCases, id: \.self) { weather in
                            ScenePreviewCell(
                                title: "\(SceneVocabulary.slopeWord(slope, language: .zhHans)) · \(SceneVocabulary.weatherWord(weather, language: .zhHans))",
                                parameters: SceneSamples.parameters(slope: slope, weather: weather),
                                context: .widget(.systemSmall)
                            )
                        }
                    }
                }
            }
            .padding()
        }
    }

    /// 规格 10.6 线稿态各情形一列。
    static func sketchColumn() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(SceneSamples.sketchCases, id: \.title) { sample in
                ScenePreviewCell(title: sample.title, parameters: sample.parameters, context: .widget(.systemSmall))
            }
        }
    }

    /// 各尺寸族一列（app 满屏按比例缩小放进来）。
    static func canvasColumn() -> some View {
        let parameters = SceneSamples.parameters(slope: .uphill, weather: .cloudy, bodyTier: 3, posture: .walking)
        let scale: CGFloat = 0.4
        return VStack(alignment: .leading, spacing: 12) {
            ForEach(SceneCanvas.allCases, id: \.self) { canvas in
                if canvas == .appScreen {
                    SceneView(parameters: parameters, context: .appScreen())
                        .frame(width: canvas.referenceSize.width, height: canvas.referenceSize.height)
                        .scaleEffect(scale, anchor: .topLeading)
                        .frame(
                            width: canvas.referenceSize.width * scale,
                            height: canvas.referenceSize.height * scale,
                            alignment: .topLeading
                        )
                        .clipShape(.rect(cornerRadius: 16))
                } else {
                    ScenePreviewCell(title: canvas.rawValue, parameters: parameters, context: .widget(canvas))
                }
            }
        }
    }
}
#endif
