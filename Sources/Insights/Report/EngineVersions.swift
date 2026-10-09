import Foundation

/// 生成一份报告时各包的版本（R-P7-3：引擎升版后的历史修订要能说清是哪一版算的）。
public struct EngineVersions: Sendable, Equatable, Codable {
    public let model: String
    public let age: String
    public let scene: String
    public let action: String
    public let insights: String

    public init(model: String, age: String, scene: String, action: String, insights: String) {
        self.model = model
        self.age = age
        self.scene = scene
        self.action = action
        self.insights = insights
    }
}
