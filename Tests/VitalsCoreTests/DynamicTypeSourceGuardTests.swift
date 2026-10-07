import Foundation
import Testing

/// 字号守门（阶段 6 Task 13）：XCUITest 无障碍审计的 Dynamic Type 一项对系统默认字体样式有已知误报（导航栏按钮、列表段头、`LabeledContent`
/// 都会被报「部分不支持」），审计里不跑它（`UITests/AccessibilityAuditTests`），改由这里守住我们自己写的那部分：app 的视图不写死字号、
/// 不缩字、不封顶，例外逐条列在下面、带理由。大字号的样子另由截图巡览的 AX3 与实机第 46 项（AX5 全程）核对。
@Suite("源码：app 的字随 Dynamic Type 变")
struct DynamicTypeSourceGuardTests {

    /// 守的写法 → 允许出现的文件（相对仓库根）与理由。
    static let allowances: [String: [String: String]] = [
        ".system(size:": [:],
        ".custom(": [:],
        "minimumScaleFactor(": [
            "App/Screens/SceneChromeLine.swift": "字幕行两行、最多缩到 0.85（阶段 5 字幕宽度，裁定 R-P5-A1）",
        ],
        "dynamicTypeSize(...": [
            "App/Screens/SceneScreenContent.swift": "场景屏叠层行与会话面板封顶 AX2（第 4 节：不让字盖掉整幅画）",
            "App/Paywall/LockedOverlay.swift": "锁定卡片与场景叠层同一档上限（第 4 节）",
        ],
    ]

    @Test("app（App/Debug 除外）只在列出的文件里写死字号、缩字或封顶")
    func onlyAllowedFontScalingExceptions() throws {
        let files = try RepositorySources.swiftFiles(in: ["App"]).filter { !$0.path.hasPrefix("App/Debug/") }
        #expect(!files.isEmpty)
        var violations: [String] = []
        for file in files {
            let code = file.source.split(separator: "\n", omittingEmptySubsequences: false)
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                .joined(separator: "\n")
            for (pattern, allowed) in Self.allowances where code.contains(pattern) && allowed[file.path] == nil {
                violations.append("\(file.path)：\(pattern)")
            }
        }
        #expect(violations.isEmpty, "写死字号、缩字或封顶要先在 allowances 里写明理由：\(violations)")
    }

    @Test("例外清单里的文件都还在用那种写法（删了写法就删例外，清单不留死条目）")
    func allowancesAreLive() throws {
        let files = Dictionary(uniqueKeysWithValues: try RepositorySources.swiftFiles(in: ["App"]).map { ($0.path, $0.source) })
        for (pattern, allowed) in Self.allowances {
            for path in allowed.keys {
                #expect(files[path]?.contains(pattern) == true, "\(path) 不再含 \(pattern)，删掉这条例外")
            }
        }
    }
}
