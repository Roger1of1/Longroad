import Foundation

/// 贡献因素把今天往哪边推：往休息（上坡）或往出发（平地）。
public enum Direction: String, Sendable, Codable, CaseIterable {
    case towardRest
    case towardGo
}
