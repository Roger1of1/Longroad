import Foundation

/// 方法页的一节：一个主题、一个标题、若干段正文（`MethodsContent.sections`）。
public struct MethodsSection: Sendable, Equatable, Identifiable {
    public let topic: MethodsTopic
    public let title: String
    public let paragraphs: [String]

    public var id: MethodsTopic { topic }

    public init(topic: MethodsTopic, title: String, paragraphs: [String]) {
        self.topic = topic
        self.title = title
        self.paragraphs = paragraphs
    }
}
