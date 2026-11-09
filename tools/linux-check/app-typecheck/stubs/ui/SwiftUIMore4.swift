// SwiftUI stub, part 4 (3 November 2026, the figure's Metal path; SDK signatures): UIKit-backed views (`UIViewRepresentable`),
// the display scale, and `ImageRenderer`, which SceneRenderingTests render the `Canvas` path with.
import UIKit

@MainActor @preconcurrency public protocol UIViewRepresentable: View where Body == Never {
    associatedtype UIViewType: UIView
    associatedtype Coordinator = Void
    typealias Context = UIViewRepresentableContext<Self>
    @MainActor @preconcurrency func makeUIView(context: Context) -> UIViewType
    @MainActor @preconcurrency func updateUIView(_ uiView: UIViewType, context: Context)
    @MainActor @preconcurrency static func dismantleUIView(_ uiView: UIViewType, coordinator: Coordinator)
    @MainActor @preconcurrency func makeCoordinator() -> Coordinator
}

extension UIViewRepresentable {
    @MainActor @preconcurrency public static func dismantleUIView(_ uiView: UIViewType, coordinator: Coordinator) {}
    @MainActor @preconcurrency public var body: Never { fatalError() }
}

extension UIViewRepresentable where Coordinator == Void {
    @MainActor @preconcurrency public func makeCoordinator() -> Void {}
}

@MainActor @preconcurrency public struct UIViewRepresentableContext<Representable: UIViewRepresentable> {
    public var coordinator: Representable.Coordinator { fatalError() }
    public var environment: EnvironmentValues { EnvironmentValues() }
}

extension EnvironmentValues {
    public var displayScale: CGFloat { get { 3 } set {} }
}

// The app delegate adaptor (D1, 8 November 2026; SDK signature).
@MainActor @preconcurrency @propertyWrapper public struct UIApplicationDelegateAdaptor<DelegateType>: DynamicProperty
where DelegateType: NSObject, DelegateType: UIApplicationDelegate {
    @MainActor @preconcurrency public var wrappedValue: DelegateType { fatalError() }
    @MainActor @preconcurrency public init(_ delegateType: DelegateType.Type = DelegateType.self) {}
}

@MainActor @preconcurrency final public class ImageRenderer<Content: View> {
    public init(content view: Content) {}
    public var content: Content { fatalError() }
    public var scale: CGFloat = 1
    public var isOpaque: Bool = false
    public var proposedSize: ProposedViewSize = .unspecified
    public var cgImage: CGImage? { nil }
}
