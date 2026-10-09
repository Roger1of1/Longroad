import Foundation
import VitalsCore

/// 隐私政策的一节：一个主题、一个标题、若干段正文（`PrivacyPolicyContent.sections`），每句两种语言（与 `MethodsSection` 同一做法）。
public struct PrivacyPolicySection: Sendable, Equatable, Identifiable {
    public let topic: PrivacyPolicyTopic
    public let title: LocalizedCopy
    public let paragraphs: [LocalizedCopy]

    public var id: PrivacyPolicyTopic { topic }

    public init(topic: PrivacyPolicyTopic, title: LocalizedCopy, paragraphs: [LocalizedCopy]) {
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
