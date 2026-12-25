@_exported import SwiftUI
import ActivityKit

@MainActor @preconcurrency public protocol Widget {
    associatedtype Body: WidgetConfiguration
    @WidgetConfigurationBuilder var body: Self.Body { get }
}
@MainActor @preconcurrency public protocol WidgetConfiguration {}
@resultBuilder public struct WidgetConfigurationBuilder {
    public static func buildBlock<C: WidgetConfiguration>(_ c: C) -> C { c }
}
public struct ActivityViewContext<Attributes: ActivityAttributes> {
    public var state: Attributes.ContentState { fatalError() }
    public var attributes: Attributes { fatalError() }
    public var isStale: Bool { false }
}
public struct ActivityConfiguration<Attributes: ActivityAttributes>: WidgetConfiguration {
    nonisolated public init<Content: View>(for attributesType: Attributes.Type, @ViewBuilder content: @escaping @MainActor (ActivityViewContext<Attributes>) -> Content, dynamicIsland: @escaping @MainActor (ActivityViewContext<Attributes>) -> DynamicIsland) {}
}
public struct DynamicIslandExpandedRegionPosition: Sendable {
    public static let leading = DynamicIslandExpandedRegionPosition()
    public static let trailing = DynamicIslandExpandedRegionPosition()
    public static let center = DynamicIslandExpandedRegionPosition()
    public static let bottom = DynamicIslandExpandedRegionPosition()
}
public protocol DynamicIslandExpandedContent {}
public struct DynamicIslandExpandedRegion<Content: View>: DynamicIslandExpandedContent {
    nonisolated public init(_ position: DynamicIslandExpandedRegionPosition, priority: Double = 0, @ViewBuilder content: () -> Content) {}
}
@resultBuilder public struct DynamicIslandExpandedContentBuilder {
    public static func buildBlock<each C: DynamicIslandExpandedContent>(_ c: repeat each C) -> _DIContent { _DIContent() }
}
public struct _DIContent: DynamicIslandExpandedContent { public init() {} }
@MainActor public struct DynamicIsland {
    public init<E: DynamicIslandExpandedContent, CL: View, CT: View, M: View>(
        @DynamicIslandExpandedContentBuilder expanded: () -> E, @ViewBuilder compactLeading: () -> CL,
        @ViewBuilder compactTrailing: () -> CT, @ViewBuilder minimal: () -> M) {}
    public func widgetURL(_ url: URL?) -> DynamicIsland { self }
}
extension View {
    public func widgetURL(_ url: URL?) -> some View { _Modified<Self>() }
    public func activityBackgroundTint(_ color: Color?) -> some View { _Modified<Self>() }
    public func activitySystemActionForegroundColor(_ color: Color?) -> some View { _Modified<Self>() }
}

public final class WidgetCenter: @unchecked Sendable {
    public static let shared = WidgetCenter()
    public func reloadAllTimelines() {}
    public func reloadTimelines(ofKind kind: String) {}
    public func getCurrentConfigurations(_ completion: @escaping (Result<[WidgetInfo], any Error>) -> Void) {}
}
/// Not Sendable, as in the SDK: a caller takes what it needs inside the callback.
public struct WidgetInfo {
    public let kind: String
    public let family: WidgetFamily
}
