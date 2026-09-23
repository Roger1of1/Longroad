import SceneRendering
import SwiftUI
import Testing

@Suite("控件强调色取色板墨线，不用系统蓝也不用珊瑚红")
struct SceneTintTests {
    @Test("浅深两套都取墨线，且对纸色底对比度 ≥ 4.5")
    func tintIsInkWithReadableContrast() {
        for scheme in [ColorScheme.light, .dark] {
            let theme = SceneTheme.resolve(scheme)
            let tint = SceneTintModifier.tint(for: scheme)
            #expect(tint == theme.ink)
            #expect(tint != theme.coral)
            #expect(tint.contrastRatio(with: theme.paper) >= 4.5)
        }
    }
}
