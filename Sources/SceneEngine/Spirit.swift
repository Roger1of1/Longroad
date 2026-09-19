import Foundation

/// 精神头（规格 10.2 轴二）：眼睛高光不透明度 ε、颈关节仰角（度，正为抬头）、抬脚高度（× 骨架默认）、步频（× 仅 app 内动画）。
public struct Spirit: Sendable, Equatable, Codable, Hashable {
    public let eyeBrightness: Double
    public let headPitchDegrees: Double
    public let footLift: Double
    public let cadenceScale: Double

    public init(eyeBrightness: Double, headPitchDegrees: Double, footLift: Double, cadenceScale: Double) {
        self.eyeBrightness = eyeBrightness
        self.headPitchDegrees = headPitchDegrees
        self.footLift = footLift
        self.cadenceScale = cadenceScale
    }
}
