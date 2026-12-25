// SwiftUI declarations the scene Home's answers use (D-UI-25, 25 December 2026), as the iOS 26 SDK's SwiftUI interface declares
// them.

extension AnyTransition {
    /// `func animation(_ animation: Animation?) -> AnyTransition` (iOS 13).
    public func animation(_ animation: Animation?) -> AnyTransition { self }
}

extension EnvironmentValues {
    /// `var accessibilityVoiceOverEnabled: Bool { get }` (iOS 15).
    public var accessibilityVoiceOverEnabled: Bool { false }
    /// `var accessibilitySwitchControlEnabled: Bool { get }` (iOS 15).
    public var accessibilitySwitchControlEnabled: Bool { false }
}

extension Text {
    /// `init(_ resource: LocalizedStringResource)` (iOS 16).
    @_disfavoredOverload nonisolated public init(_ resource: LocalizedStringResource) { self.init(verbatim: "") }
}
