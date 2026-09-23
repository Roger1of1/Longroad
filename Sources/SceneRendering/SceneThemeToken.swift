import Foundation

/// 规格 10.8 色板的九个令牌，按规格列出的顺序。占位渲染器与以后的分层合成器用同一套令牌。
public enum SceneThemeToken: String, Sendable, CaseIterable {
    /// 纸：底色、空白天空。
    case paper
    /// 杏：天空近地平线的暖光（深色版为暗金）。
    case apricot
    /// 淡紫：天空上部（深色版为深灰蓝）。
    case lavender
    /// 雾：多云与雨天的天空、远山之间的雾。
    case mist
    /// 灰蓝：远山、云。
    case grayBlue
    /// 沙：坡面填色。
    case sand
    /// 赭：路径、投影虚线、书。
    case ochre
    /// 珊瑚：全画面只出现一处，永远在人身上或人手里（规格 10.8）。
    case coral
    /// 墨线：线稿、人物剪影、单色模式唯一的颜色。
    case ink
}
