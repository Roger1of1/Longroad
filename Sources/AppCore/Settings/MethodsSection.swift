import Foundation
import VitalsCore

/// 方法页的一节：一个主题、一个标题、若干段正文（`MethodsContent.sections`），每句两种语言（阶段 5 copy-en）。
public struct MethodsSection: Sendable, Equatable, Identifiable {
    public let topic: MethodsTopic
    public let title: LocalizedCopy
    public let paragraphs: [LocalizedCopy]

    public var id: MethodsTopic { topic }

    public init(topic: MethodsTopic, title: LocalizedCopy, paragraphs: [LocalizedCopy]) {
        self.topic = topic
        self.title = title
        self.paragraphs = paragraphs
    }

    /// 标题在 `language` 下的文字。
    public func title(_ language: CopyLanguage) -> String {
        title.text(language)
    }

    /// 正文在 `language` 下的各段。
    public func paragraphs(_ language: CopyLanguage) -> [String] {
        paragraphs.map { $0.text(language) }
    }
}
