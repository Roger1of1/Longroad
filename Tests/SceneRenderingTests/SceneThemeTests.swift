import SwiftUI
import Testing
@testable import SceneRendering

/// 主题令牌（规格 10.8 色板）：深浅两套都齐、深色是重画不是调暗、墨线在两套里都读得清。
@Suite("主题令牌")
struct SceneThemeTests {

    @Test("深浅两套九个令牌都齐：套内各不相同，深色逐个重画")
    func bothThemesComplete() {
        #expect(SceneThemeToken.allCases.count == 9)
        for theme in [SceneTheme.light, .dark] {
            let colors = Set(SceneThemeToken.allCases.map { theme[$0] })
            #expect(colors.count == SceneThemeToken.allCases.count)
        }
        for token in SceneThemeToken.allCases {
            #expect(SceneTheme.light[token] != SceneTheme.dark[token], "\(token) 深色没有重画")
        }
    }

    @Test("浅色逐字取规格 10.8")
    func lightMatchesSpec() {
        let expected: [SceneThemeToken: UInt32] = [
            .paper: 0xF7F4EE, .apricot: 0xF2D6BE, .lavender: 0xC9CFE6, .mist: 0xDDE3EC, .grayBlue: 0x6F7FA6,
            .sand: 0xD9B98A, .ochre: 0xB98A4E, .coral: 0xE8735C, .ink: 0x3F4756,
        ]
        for token in SceneThemeToken.allCases {
            #expect(SceneTheme.light[token].hex == expected[token])
        }
    }

    @Test("墨线对纸与天空 ≥ 4.5:1、对坡面 ≥ 3:1（两套各自验证，WCAG 相对亮度）")
    func inkContrast() {
        for theme in [SceneTheme.light, .dark] {
            for background in [theme.paper, theme.apricot, theme.lavender, theme.mist] {
                #expect(theme.ink.contrastRatio(with: background) >= 4.5)
            }
            #expect(theme.ink.contrastRatio(with: theme.sand) >= 3)
        }
    }

    @Test("深浅按 colorScheme 选")
    func resolvesByColorScheme() {
        #expect(SceneTheme.resolve(.light) == .light)
        #expect(SceneTheme.resolve(.dark) == .dark)
    }

    @Test("颜色值：十六进制往返、黑白对比 21:1、混合端点")
    func sceneColorBasics() {
        #expect(SceneColor(hex: 0xE8735C).hex == 0xE8735C)
        let black = SceneColor(hex: 0x000000)
        let white = SceneColor(hex: 0xFFFFFF)
        #expect(isApproximatelyEqual(black.contrastRatio(with: white), 21, tolerance: 1e-9))
        #expect(black.mixed(with: white, by: 0) == black)
        #expect(black.mixed(with: white, by: 1) == white)
        #expect(black.mixed(with: white, by: 2) == white)
    }
}
