import SwiftUI

/// 一个 sRGB 颜色值（主题令牌的存储形式）：纯值、可比较、可算 WCAG 相对亮度与对比度，测试不必经过 SwiftUI `Color`。
public struct SceneColor: Sendable, Equatable, Hashable {
    /// sRGB 分量 ∈ [0, 1]。
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = Self.unit(red)
        self.green = Self.unit(green)
        self.blue = Self.unit(blue)
    }

    /// `0xRRGGBB`。
    public init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    /// 回写成 `0xRRGGBB`（各分量四舍五入到 8 位）。
    public var hex: UInt32 {
        (Self.byte(red) << 16) | (Self.byte(green) << 8) | Self.byte(blue)
    }

    public var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue)
    }

    /// WCAG 2.x 相对亮度。
    public var relativeLuminance: Double {
        0.2126 * Self.linear(red) + 0.7152 * Self.linear(green) + 0.0722 * Self.linear(blue)
    }

    /// WCAG 2.x 对比度 ∈ [1, 21]，与参数顺序无关。
    public func contrastRatio(with other: SceneColor) -> Double {
        let a = relativeLuminance
        let b = other.relativeLuminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// 在 sRGB 空间线性混合：`fraction` 0 = 自己，1 = `other`（钳到 [0, 1]）。
    public func mixed(with other: SceneColor, by fraction: Double) -> SceneColor {
        let t = Self.unit(fraction)
        return SceneColor(
            red: red + (other.red - red) * t,
            green: green + (other.green - green) * t,
            blue: blue + (other.blue - blue) * t
        )
    }

    // MARK: - 私有

    private static func unit(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }

    private static func byte(_ value: Double) -> UInt32 {
        UInt32((unit(value) * 255).rounded())
    }

    private static func linear(_ channel: Double) -> Double {
        channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }
}
