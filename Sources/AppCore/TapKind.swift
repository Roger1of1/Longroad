import Foundation

/// app 满屏上的一次点击：单击或双击（规格 10.5「开始」表、10.6 app 屏手势）。
/// 单击要等双击的识别窗过了才定——这是 SwiftUI 的手势仲裁，`GestureArbiter` 只收已定的结果。
public enum TapKind: String, Sendable, Equatable, CaseIterable {
    case single
    case double
}
