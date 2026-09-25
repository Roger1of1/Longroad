import Foundation

/// 周报的一句：话题 + 判定。
public struct DigestSentence: Sendable, Equatable, Codable {
    public let topic: DigestTopic
    public let verdict: DigestVerdict

    public init(topic: DigestTopic, verdict: DigestVerdict) {
        self.topic = topic
        self.verdict = verdict
    }
}
