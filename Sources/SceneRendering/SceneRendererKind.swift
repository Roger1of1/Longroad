import Foundation

/// 渲染实现的名字。现在只有占位渲染器；规格 10.8 的分层手绘合成器就位后在这里加一个 case。
public enum SceneRendererKind: String, Sendable, CaseIterable {
    /// SF Symbols + 几何线条的占位画面：诚实表达六个参数，不假装是成品美术。
    case placeholder
}
