import SwiftUI

/// 场景主题令牌（规格 10.8「色板」；阶段 3 计划 Global Constraints「常量集中」五处之一）。
///
/// 浅色九色逐字取规格 10.8（2026-09-18 定调）。深色版规格只给方向——「重画天空（深灰蓝到暗金），不是调暗」——
/// 色值是**裁定值，规格未给**（2026-09-23，Task 13 占位版）：天空上部深灰蓝、近地平线暗金；墨线翻成暖白以保持
/// 线稿对任何相邻填色 ≥ 4.5:1（测试按 WCAG 相对亮度计算）。设计稿定稿后与真美术一起重录。
///
/// 规格 10.6 旧表（sky.clear / ground.fill / figure.accent…）是卡通配色，已被 10.8 取代，不再使用。
public struct SceneTheme: Sendable, Equatable {
    public let paper: SceneColor
    public let apricot: SceneColor
    public let lavender: SceneColor
    public let mist: SceneColor
    public let grayBlue: SceneColor
    public let sand: SceneColor
    public let ochre: SceneColor
    public let coral: SceneColor
    public let ink: SceneColor

    public init(
        paper: SceneColor,
        apricot: SceneColor,
        lavender: SceneColor,
        mist: SceneColor,
        grayBlue: SceneColor,
        sand: SceneColor,
        ochre: SceneColor,
        coral: SceneColor,
        ink: SceneColor
    ) {
        self.paper = paper
        self.apricot = apricot
        self.lavender = lavender
        self.mist = mist
        self.grayBlue = grayBlue
        self.sand = sand
        self.ochre = ochre
        self.coral = coral
        self.ink = ink
    }

    /// 按令牌取色；`switch` 穷尽，漏一个令牌编译不过。
    public subscript(token: SceneThemeToken) -> SceneColor {
        switch token {
        case .paper: paper
        case .apricot: apricot
        case .lavender: lavender
        case .mist: mist
        case .grayBlue: grayBlue
        case .sand: sand
        case .ochre: ochre
        case .coral: coral
        case .ink: ink
        }
    }

    /// 浅色（规格 10.8 原值）。
    public static let light = SceneTheme(
        paper: SceneColor(hex: 0xF7F4EE),
        apricot: SceneColor(hex: 0xF2D6BE),
        lavender: SceneColor(hex: 0xC9CFE6),
        mist: SceneColor(hex: 0xDDE3EC),
        grayBlue: SceneColor(hex: 0x6F7FA6),
        sand: SceneColor(hex: 0xD9B98A),
        ochre: SceneColor(hex: 0xB98A4E),
        coral: SceneColor(hex: 0xE8735C),
        ink: SceneColor(hex: 0x3F4756)
    )

    /// 深色（裁定值，规格未给：见类型注释）。
    public static let dark = SceneTheme(
        paper: SceneColor(hex: 0x171B26),
        apricot: SceneColor(hex: 0x6B5433),
        lavender: SceneColor(hex: 0x232A40),
        mist: SceneColor(hex: 0x2E3546),
        grayBlue: SceneColor(hex: 0x8391B8),
        sand: SceneColor(hex: 0x4A3D2C),
        ochre: SceneColor(hex: 0xB08A55),
        coral: SceneColor(hex: 0xEE8A6E),
        ink: SceneColor(hex: 0xECE6DA)
    )

    /// 深浅色从 `@Environment(\.colorScheme)` 来；未知的新配色方案按浅色。
    public static func resolve(_ colorScheme: ColorScheme) -> SceneTheme {
        colorScheme == .dark ? .dark : .light
    }

    /// 描边 2.5 pt（规格 10.2 / 10.6）。
    public static let strokeWidth: CGFloat = 2.5
    /// 线稿态描边 1.5 pt（规格 10.6）。
    public static let sketchStrokeWidth: CGFloat = 1.5
    /// 虚线坡面的虚线节奏 [6, 4] pt（阶段 3 计划 Task 13 核心规则「坡面轮廓虚线 [6, 4]」）。
    public static let dashedGroundPattern: [CGFloat] = [6, 4]
}
