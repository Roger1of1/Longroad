// WidgetKit surface added by the full-app harness (iOS 26 SDK signatures).
import Foundation
import SwiftUI
import ActivityKit

public protocol TimelineEntry {
    var date: Date { get }
    var relevance: TimelineEntryRelevance? { get }
}
extension TimelineEntry { public var relevance: TimelineEntryRelevance? { nil } }
// Not Sendable, as in the SDK (an entry that stored one stopped being Sendable: Xcode Cloud build 11).
public struct TimelineEntryRelevance { public init(score: Float, duration: TimeInterval = 0) {} }
public struct TimelineReloadPolicy: Equatable, Sendable {
    public static let atEnd = TimelineReloadPolicy()
    public static let never = TimelineReloadPolicy()
    public static func after(_ date: Date) -> TimelineReloadPolicy { TimelineReloadPolicy() }
}
public struct Timeline<EntryType: TimelineEntry> {
    public let entries: [EntryType]
    public let policy: TimelineReloadPolicy
    public init(entries: [EntryType], policy: TimelineReloadPolicy) { self.entries = entries; self.policy = policy }
}
public enum WidgetFamily: Int, CaseIterable, Sendable, CustomDebugStringConvertible {
    case systemSmall, systemMedium, systemLarge, systemExtraLarge, accessoryCorner, accessoryCircular, accessoryRectangular, accessoryInline
    public var debugDescription: String { "" }
}
public struct TimelineProviderContext: Sendable {
    public var family: WidgetFamily { .systemSmall }
    public var isPreview: Bool { false }
    public var displaySize: CGSize { .zero }
}
public protocol TimelineProvider {
    associatedtype Entry: TimelineEntry
    typealias Context = TimelineProviderContext
    func placeholder(in context: Context) -> Entry
    func getSnapshot(in context: Context, completion: @escaping @Sendable (Entry) -> Void)
    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<Entry>) -> Void)
}
public struct StaticConfiguration<Content: View>: WidgetConfiguration {
    nonisolated public init<Provider: TimelineProvider>(kind: String, provider: Provider, @ViewBuilder content: @escaping (Provider.Entry) -> Content) {}
}
extension WidgetConfiguration {
    public func configurationDisplayName(_ displayName: Text) -> some WidgetConfiguration { _WC() }
    @_disfavoredOverload public func configurationDisplayName<S: StringProtocol>(_ displayName: S) -> some WidgetConfiguration { _WC() }
    public func configurationDisplayName(_ displayNameKey: LocalizedStringKey) -> some WidgetConfiguration { _WC() }
    public func description(_ description: Text) -> some WidgetConfiguration { _WC() }
    @_disfavoredOverload public func description<S: StringProtocol>(_ description: S) -> some WidgetConfiguration { _WC() }
    public func description(_ descriptionKey: LocalizedStringKey) -> some WidgetConfiguration { _WC() }
    public func supportedFamilies(_ families: [WidgetFamily]) -> some WidgetConfiguration { _WC() }
    public func contentMarginsDisabled() -> some WidgetConfiguration { _WC() }
}
public struct _WC: WidgetConfiguration { nonisolated public init() {} }
@MainActor @preconcurrency public protocol WidgetBundle {
    associatedtype Body: Widget
    init()
    @WidgetBundleBuilder var body: Self.Body { get }
}
extension WidgetBundle { public static func main() {} }
public struct _WidgetTuple: Widget { public var body: _WC { _WC() }; nonisolated public init() {} }
@resultBuilder public struct WidgetBundleBuilder {
    public static func buildBlock<each W: Widget>(_ w: repeat each W) -> _WidgetTuple { _WidgetTuple() }
}
public enum WidgetRenderingMode: Equatable, Sendable { case fullColor, accented, vibrant }
extension EnvironmentValues {
    public var widgetRenderingMode: WidgetRenderingMode { .fullColor }
    public var widgetFamily: WidgetFamily { .systemSmall }
    public var showsWidgetContainerBackground: Bool { true }
    public var isActivityFullscreen: Bool { false }
    public var activityFamily: ActivityFamily { .medium }
}
public enum ActivityFamily: Sendable, Equatable { case small, medium }
extension View {
    public func widgetAccentable(_ accentable: Bool = true) -> some View { _Modified<Self>() }
    public func containerBackground<V: View>(for container: ContainerBackgroundPlacement, alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _Modified<Self>() }
    public func containerBackground<S: ShapeStyle>(_ style: S, for container: ContainerBackgroundPlacement) -> some View { _Modified<Self>() }
}
public struct ContainerBackgroundPlacement: Sendable { public static let widget = ContainerBackgroundPlacement() }
public struct AccessoryWidgetBackground: View {
    nonisolated public init() {}
    public var body: Never { fatalError() }
}

// Widget and Live Activity preview macros (`#Preview(_:as:widget:timeline:)`, `#Preview(_:as:using:widget:contentStates:)`),
// as plain functions for preview.py's rewrite.
@resultBuilder public struct PreviewTimelineBuilder {
    public static func buildExpression(_ e: any TimelineEntry) -> [any TimelineEntry] { [e] }
    public static func buildBlock(_ c: [any TimelineEntry]...) -> [any TimelineEntry] { c.flatMap { $0 } }
}
@resultBuilder public struct ActivityContentStateBuilder<State> {
    public static func buildExpression(_ e: State) -> [State] { [e] }
    public static func buildBlock(_ c: [State]...) -> [State] { c.flatMap { $0 } }
}
public enum ActivityPreviewViewKind: Sendable {
    case content
    case dynamicIsland(DynamicIslandPreviewViewKind)
}
public enum DynamicIslandPreviewViewKind: Sendable { case compact, expanded, minimal }
@MainActor public func __widgetPreview<W: Widget>(_ name: String? = nil, as family: WidgetFamily, widget: () -> W, @PreviewTimelineBuilder timeline: () -> [any TimelineEntry]) {}
@MainActor public func __widgetPreview<W: Widget, A: ActivityAttributes>(_ name: String? = nil, as viewKind: ActivityPreviewViewKind, using attributes: A, widget: () -> W, @ActivityContentStateBuilder<A.ContentState> contentStates: () -> [A.ContentState]) {}
