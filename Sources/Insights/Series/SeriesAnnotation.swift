import Foundation

/// 序列上的一段标注（渲染用键，不存文字）。
public struct SeriesAnnotation: Sendable, Equatable, Codable {
    public let id: String
    public let kind: AnnotationKind
    public let days: ClosedRange<LocalDay>
    public let detailKey: String?

    public init(id: String, kind: AnnotationKind, days: ClosedRange<LocalDay>, detailKey: String?) {
        self.id = id
        self.kind = kind
        self.days = days
        self.detailKey = detailKey
    }
}
