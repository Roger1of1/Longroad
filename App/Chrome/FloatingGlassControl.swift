import SwiftUI

/// 场景上的浮动控件的 Liquid Glass（阶段 6 裁定 R-P6-5）：只给场景屏两处用——左上的设置按钮与会话面板，二者放在同一个
/// `GlassEffectContainer` 里。别处一律用系统件自带的玻璃；不做着色玻璃、不做形变动画，组件不用。点击区不小于 44 pt。
/// 「降低透明度」下系统自动退回不透明（第 5 节）。
struct FloatingGlassControl<ControlShape: Shape>: ViewModifier {
    let shape: ControlShape

    func body(content: Content) -> some View {
        content
            .frame(minWidth: ChromeMetrics.minimumHitTarget, minHeight: ChromeMetrics.minimumHitTarget)
            .contentShape(shape)
            .glassEffect(.regular.interactive(), in: shape)
    }
}

extension View {
    /// 场景上的浮动控件（见 `FloatingGlassControl`）。
    func floatingGlassControl<ControlShape: Shape>(in shape: ControlShape) -> some View {
        modifier(FloatingGlassControl(shape: shape))
    }
}
