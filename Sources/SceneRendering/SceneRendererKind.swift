import Foundation

/// 渲染实现的名字。The watercolor renderer draws every family since 24 October 2026 (D-UI-13); the placeholder stays as its
/// fallback when the art cannot be read (`SceneRendererRegistry`).
public enum SceneRendererKind: String, Sendable, CaseIterable {
    /// SF Symbols + 几何线条的占位画面：诚实表达六个参数，不假装是成品美术。
    case placeholder
    /// The illustrator's figure and the watercolor sky and hill (`WatercolorRenderer`).
    case watercolor
}
