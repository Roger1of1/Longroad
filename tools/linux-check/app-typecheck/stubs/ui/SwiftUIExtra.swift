// SwiftUI 替身的补充（车道 4：付费墙、设置、方法页用到的接口）。签名按 iOS 26 SDK 写；返回值都是 `_Modified`。

import UniformTypeIdentifiers

// MARK: - 环境里的动作

public struct DismissAction {
    nonisolated public init() {}
    @MainActor public func callAsFunction() {}
}

public struct OpenURLAction {
    nonisolated public init() {}
    @MainActor public func callAsFunction(_ url: URL) {}
}

public enum ScenePhase: Sendable, Equatable, Hashable { case background, inactive, active }

// MARK: - 观察

@propertyWrapper @dynamicMemberLookup public struct Bindable<Value> {
    nonisolated public init(wrappedValue: Value) where Value: AnyObject & Observable { fatalError() }
    nonisolated public init(_ wrappedValue: Value) where Value: AnyObject & Observable { fatalError() }
    public var wrappedValue: Value { fatalError() }
    public var projectedValue: Bindable<Value> { self }
    public subscript<Subject>(dynamicMember keyPath: ReferenceWritableKeyPath<Value, Subject>) -> Binding<Subject> where Value: AnyObject {
        fatalError()
    }
}

@propertyWrapper public struct FocusState<Value: Hashable>: DynamicProperty {
    @propertyWrapper public struct Binding {
        nonisolated public init(wrappedValue: Value) { fatalError() }
        public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
        public var projectedValue: FocusState<Value>.Binding { self }
    }
    nonisolated public init() where Value == Bool {}
    nonisolated public init<T: Hashable>() where Value == T? {}
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: FocusState<Value>.Binding { fatalError() }
}

// MARK: - 控件

public struct ToggleStyleConfiguration {
    public struct Label: View {
        public var body: Never { fatalError() }
    }
    public let label: ToggleStyleConfiguration.Label
    @SwiftUI.Binding public var isOn: Bool
    public var isMixed: Bool
}

@MainActor @preconcurrency public protocol ToggleStyle {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency func makeBody(configuration: Self.Configuration) -> Self.Body
    typealias Configuration = ToggleStyleConfiguration
}

public struct SwitchToggleStyle: ToggleStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> Never { fatalError() }
}

extension ToggleStyle where Self == SwitchToggleStyle {
    public static var `switch`: SwitchToggleStyle { SwitchToggleStyle() }
}

public struct ButtonToggleStyle: ToggleStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> Never { fatalError() }
}

extension ToggleStyle where Self == ButtonToggleStyle {
    public static var button: ButtonToggleStyle { ButtonToggleStyle() }
}

public struct Toggle<Label: View>: View {
    nonisolated public init(isOn: SwiftUI.Binding<Bool>, @ViewBuilder label: () -> Label) {}
    public var body: Never { fatalError() }
}

extension Toggle where Label == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, isOn: SwiftUI.Binding<Bool>) {}
}

extension Toggle where Label == ToggleStyleConfiguration.Label {
    nonisolated public init(_ configuration: ToggleStyleConfiguration) {}
}

public struct TextField<Label: View>: View {
    public var body: Never { fatalError() }
}

extension TextField where Label == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, text: SwiftUI.Binding<String>) {}
    nonisolated public init(_ titleKey: LocalizedStringKey, text: SwiftUI.Binding<String>, prompt: Text?) {}
    nonisolated public init<F: ParseableFormatStyle>(_ titleKey: LocalizedStringKey, value: SwiftUI.Binding<F.FormatInput?>, format: F,
                                                     prompt: Text? = nil) where F.FormatOutput == String {}
    nonisolated public init<F: ParseableFormatStyle>(_ titleKey: LocalizedStringKey, value: SwiftUI.Binding<F.FormatInput>, format: F,
                                                     prompt: Text? = nil) where F.FormatOutput == String {}
}

public struct SecureField<Label: View>: View {
    public var body: Never { fatalError() }
}

extension SecureField where Label == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, text: SwiftUI.Binding<String>) {}
    nonisolated public init(_ titleKey: LocalizedStringKey, text: SwiftUI.Binding<String>, prompt: Text?) {}
}

public struct DatePickerComponents: OptionSet, Sendable {
    public let rawValue: UInt
    nonisolated public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let date = DatePickerComponents(rawValue: 1)
    public static let hourAndMinute = DatePickerComponents(rawValue: 2)
}

public struct DatePicker<Label: View>: View {
    public var body: Never { fatalError() }
}

extension DatePicker where Label == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, selection: SwiftUI.Binding<Date>,
                            displayedComponents: DatePickerComponents = [.hourAndMinute, .date]) {}
    nonisolated public init(_ titleKey: LocalizedStringKey, selection: SwiftUI.Binding<Date>, in range: PartialRangeThrough<Date>,
                            displayedComponents: DatePickerComponents = [.hourAndMinute, .date]) {}
    nonisolated public init(_ titleKey: LocalizedStringKey, selection: SwiftUI.Binding<Date>, in range: ClosedRange<Date>,
                            displayedComponents: DatePickerComponents = [.hourAndMinute, .date]) {}
}

public protocol Transferable {}
extension String: Transferable {}
extension URL: Transferable {}

public struct ShareLink<Data: RandomAccessCollection, PreviewImage, PreviewIcon, Label: View>: View where Data.Element: Transferable {
    public var body: Never { fatalError() }
}

extension ShareLink where Data == CollectionOfOne<String>, PreviewImage == Never, PreviewIcon == Never, Label == DefaultShareLinkLabel {
    nonisolated public init(_ titleKey: LocalizedStringKey, item: String, subject: Text? = nil, message: Text? = nil) {}
}

extension ShareLink where Data == CollectionOfOne<URL>, PreviewImage == Never, PreviewIcon == Never, Label == DefaultShareLinkLabel {
    nonisolated public init(_ titleKey: LocalizedStringKey, item: URL, subject: Text? = nil, message: Text? = nil) {}
}

extension ShareLink where Data == CollectionOfOne<String>, PreviewImage == Never, PreviewIcon == Never {
    nonisolated public init(item: String, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) {}
}

extension ShareLink where Data == CollectionOfOne<URL>, PreviewImage == Never, PreviewIcon == Never {
    nonisolated public init(item: URL, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) {}
}

public struct DefaultShareLinkLabel: View {
    public var body: Never { fatalError() }
}

public struct NavigationStack<Data, Root: View>: View {
    public var body: Never { fatalError() }
}

extension NavigationStack where Data == NavigationPath {
    nonisolated public init(@ViewBuilder root: () -> Root) {}
}

extension NavigationStack where Data: MutableCollection & RandomAccessCollection & RangeReplaceableCollection, Data.Element: Hashable {
    nonisolated public init(path: SwiftUI.Binding<Data>, @ViewBuilder root: () -> Root) {}
}

public struct NavigationPath {
    nonisolated public init() {}
}

public struct ScrollViewProxy {
    public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {}
}

public struct ScrollViewReader<Content: View>: View {
    nonisolated public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) {}
    public var body: Never { fatalError() }
}

public struct ToolbarItemPlacement: Sendable {
    public static let keyboard = ToolbarItemPlacement()
    public static let automatic = ToolbarItemPlacement()
    public static let topBarTrailing = ToolbarItemPlacement()
}

public struct ToolbarPlacement: Sendable {
    public static let navigationBar = ToolbarPlacement()
}

/// 替身里当视图（SDK 里是 `ToolbarContent`，经 `@ToolbarContentBuilder` 的 `toolbar(content:)` 收）。
public struct ToolbarItemGroup<Content: View>: View {
    nonisolated public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {}
    public var body: Never { fatalError() }
}

public struct Capsule: InsettableShape {
    nonisolated public init(style: RoundedCornerStyle = .continuous) {}
    nonisolated public func path(in rect: CGRect) -> Path { Path() }
}

public struct Circle: InsettableShape {
    nonisolated public init() {}
    nonisolated public func path(in rect: CGRect) -> Path { Path() }
}

public struct Group<Content: View>: View {
    nonisolated public init(@ViewBuilder content: () -> Content) {}
    public var body: Never { fatalError() }
}

public struct GeometryProxy {
    public var size: CGSize { .zero }
    /// The safe area's insets (`GeometryProxy.safeAreaInsets`, iOS 13).
    public var safeAreaInsets: EdgeInsets { EdgeInsets() }
}

public struct GeometryReader<Content: View>: View {
    nonisolated public init(@ViewBuilder content: @escaping (GeometryProxy) -> Content) {}
    public var body: Never { fatalError() }
}

public struct TextSelectability: Sendable {
    public static let enabled = TextSelectability()
    public static let disabled = TextSelectability()
}

public struct TextInputAutocapitalization: Sendable {
    public static let never = TextInputAutocapitalization()
    public static let sentences = TextInputAutocapitalization()
}

public enum UIKeyboardType: Sendable { case `default`, numberPad, decimalPad, asciiCapable, URL }

public struct UITextContentType: Sendable, Hashable {
    public static let password = UITextContentType()
    public static let newPassword = UITextContentType()
    public static let username = UITextContentType()
}

public struct AccessibilityActionKind: Sendable {
    public static let `default` = AccessibilityActionKind()
    public static let escape = AccessibilityActionKind()
    public static let magicTap = AccessibilityActionKind()
}


// MARK: - 修饰

extension View {
    public func task(priority: TaskPriority = .userInitiated, @_inheritActorContext _ action: @escaping @Sendable @isolated(any) () async -> Void) -> some View {
        _Modified<Self>()
    }
    public func task<T: Equatable>(id value: T, priority: TaskPriority = .userInitiated,
                                   @_inheritActorContext _ action: @escaping @Sendable @isolated(any) () async -> Void) -> some View { _Modified<Self>() }
    public func onAppear(perform action: (() -> Void)? = nil) -> some View { _Modified<Self>() }
    public func onDisappear(perform action: (() -> Void)? = nil) -> some View { _Modified<Self>() }
    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping (_ oldValue: V, _ newValue: V) -> Void) -> some View {
        _Modified<Self>()
    }
    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping () -> Void) -> some View { _Modified<Self>() }

    public func sheet<Item: Identifiable, Content: View>(item: SwiftUI.Binding<Item?>, onDismiss: (() -> Void)? = nil,
                                                         @ViewBuilder content: @escaping (Item) -> Content) -> some View {
        _Modified<Self>()
    }
    public func fileImporter(isPresented: SwiftUI.Binding<Bool>, allowedContentTypes: [UTType],
                             onCompletion: @escaping (Result<URL, any Error>) -> Void) -> some View { _Modified<Self>() }
    public func interactiveDismissDisabled(_ isDisabled: Bool = true) -> some View { _Modified<Self>() }
    public func confirmationDialog<A: View, M: View, T>(_ titleKey: LocalizedStringKey, isPresented: SwiftUI.Binding<Bool>,
                                                        titleVisibility: Visibility = .automatic, presenting data: T?,
                                                        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M) -> some View {
        _Modified<Self>()
    }
    public func confirmationDialog<A: View, T>(_ titleKey: LocalizedStringKey, isPresented: SwiftUI.Binding<Bool>,
                                               titleVisibility: Visibility = .automatic, presenting data: T?,
                                               @ViewBuilder actions: (T) -> A) -> some View {
        _Modified<Self>()
    }
    public func confirmationDialog<A: View, M: View>(_ titleKey: LocalizedStringKey, isPresented: SwiftUI.Binding<Bool>,
                                                     titleVisibility: Visibility = .automatic,
                                                     @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View {
        _Modified<Self>()
    }
    public func confirmationDialog<A: View>(_ titleKey: LocalizedStringKey, isPresented: SwiftUI.Binding<Bool>,
                                            titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A) -> some View {
        _Modified<Self>()
    }
    public func navigationDestination<D: Hashable, C: View>(for data: D.Type, @ViewBuilder destination: @escaping (D) -> C) -> some View {
        _Modified<Self>()
    }
    public func toolbar(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View { _Modified<Self>() }
    public func toolbar<Content: View>(@ViewBuilder content: () -> Content) -> some View { _Modified<Self>() }
    public func navigationBarBackButtonHidden(_ hidesBackButton: Bool = true) -> some View { _Modified<Self>() }

    public func toggleStyle<S: ToggleStyle>(_ style: S) -> some View { _Modified<Self>() }
    public func labelsHidden() -> some View { _Modified<Self>() }
    public func focused(_ condition: FocusState<Bool>.Binding) -> some View { _Modified<Self>() }
    public func focused<Value: Hashable>(_ binding: FocusState<Value>.Binding, equals value: Value) -> some View { _Modified<Self>() }
    public func keyboardType(_ type: UIKeyboardType) -> some View { _Modified<Self>() }
    public func textContentType(_ textContentType: UITextContentType?) -> some View { _Modified<Self>() }
    public func textInputAutocapitalization(_ autocapitalization: TextInputAutocapitalization?) -> some View { _Modified<Self>() }
    public func autocorrectionDisabled(_ disable: Bool = true) -> some View { _Modified<Self>() }
    public func textSelection(_ selectability: TextSelectability) -> some View { _Modified<Self>() }
    public func tag<V: Hashable>(_ tag: V) -> some View { _Modified<Self>() }
    public func id<ID: Hashable>(_ id: ID) -> some View { _Modified<Self>() }

    public func accessibilityValue(_ valueDescription: Text) -> some View { _Modified<Self>() }
    public func accessibilityValue(_ valueKey: LocalizedStringKey) -> some View { _Modified<Self>() }
    public func accessibilityHint(_ hint: Text) -> some View { _Modified<Self>() }
    public func accessibilityHint(_ hintKey: LocalizedStringKey) -> some View { _Modified<Self>() }
    public func accessibilityInputLabels(_ inputLabels: [Text]) -> some View { _Modified<Self>() }
    public func accessibilityAdjustableAction(_ handler: @escaping (AccessibilityAdjustmentDirection) -> Void) -> some View {
        _Modified<Self>()
    }
    public func accessibilityRemoveTraits(_ traits: AccessibilityTraits) -> some View { _Modified<Self>() }
    public func accessibilityAction(_ actionKind: AccessibilityActionKind = .default, _ handler: @escaping () -> Void) -> some View {
        _Modified<Self>()
    }
    public func accessibilityAction(named nameKey: LocalizedStringKey, _ handler: @escaping () -> Void) -> some View { _Modified<Self>() }
    public func accessibilityActions<Content: View>(@ViewBuilder _ content: () -> Content) -> some View { _Modified<Self>() }
    public func accessibilityRepresentation<V: View>(@ViewBuilder representation: () -> V) -> some View { _Modified<Self>() }
    public func accessibilitySortPriority(_ sortPriority: Double) -> some View { _Modified<Self>() }
    public func accessibilityHeading(_ level: AccessibilityHeadingLevel) -> some View { _Modified<Self>() }
}

public enum AccessibilityHeadingLevel: Sendable { case unspecified, h1, h2, h3, h4, h5, h6 }

// MARK: - 动画（方法页的目录跳转）

public struct Animation: Sendable, Equatable {
    public static let `default` = Animation()
}

public func withAnimation<Result>(_ animation: Animation? = .default, _ body: () throws -> Result) rethrows -> Result {
    try body()
}
