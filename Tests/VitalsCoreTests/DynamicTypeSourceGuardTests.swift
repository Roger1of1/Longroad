import Foundation
import Testing

/// 字号守门（阶段 6 Task 13）：XCUITest 无障碍审计的 Dynamic Type 一项对系统默认字体样式有已知误报（导航栏按钮、列表段头、`LabeledContent`
/// 都会被报「部分不支持」），审计里不跑它（`UITests/AccessibilityAuditTests`），改由这里守住我们自己写的那部分：视图不写死字号、
/// 不缩字、不封顶，例外逐条列在下面、带理由。大字号的样子另由截图巡览的 AX3 与实机第 46 项（AX5 全程）核对。
///
/// Field Notebook（D-UI-9、计划 2026-10-10 第 1a 步）起扫 `App`、`Shared`、`Widget` 三处：设计系统的字体与记号放在 `Shared/Notebook/`
///（app 与 widget 都编，D-UI-10 第 1 条），Live Activity 也用它们。随包字体只经 `Shared/Notebook/NotebookFont.swift` 的
/// `Font.custom(_:size:relativeTo:)` 取，所以 `.custom(` 只放行那一个文件，而且每处都要带 `relativeTo:`、全仓不许 `fixedSize:`。
/// One exception since 18 November 2026: picture fonts, timer glyphs that are pictures and not letters (`pictureFontFiles`).
@Suite("源码：app 与组件的字随 Dynamic Type 变")
struct DynamicTypeSourceGuardTests {

    /// 扫的目录；`App/Debug/`（DEBUG 调试页）除外。
    static let scannedFolders = ["App", "Shared", "Widget"]
    static let excludedPrefix = "App/Debug/"

    /// 守的写法 → 允许出现的文件（相对仓库根）与理由。
    static let allowances: [String: [String: String]] = [
        ".system(size:": [:],
        ".custom(": [
            "Shared/Notebook/NotebookFont.swift": "Field Notebook 随包字体（D-UI-9）：唯一一处 Font.custom(_:size:relativeTo:)，跟随 Dynamic Type；角色都在这个文件里",
            "Widget/DrawnFigure/DrawnFigureLoopView.swift": pictureFontReason,
        ],
        "minimumScaleFactor(": [
            "Widget/Views/AccessoryRectangularView.swift": "锁屏矩形组件的高度由系统定：占位句与锁定句一行，缩到 0.6 不截断（规格 10.6 家族表）",
            "Widget/Views/SceneCaptionView.swift": "组件画面底部的字幕行：年龄行、占位句与锁定句不截，放不下就缩到 0.7（组件尺寸由系统定）",
            "Widget/LiveActivity/FocusActivityLockScreenView.swift": "Live Activity 锁屏那一条的高度由系统封顶：标签下那一句两行、缩到 0.8",
            "Widget/LiveActivity/FocusIslandRegions.swift": "灵动岛展开区的高度由系统封顶：标签下那一句两行、缩到 0.8",
            "Widget/LiveActivity/UpcomingWeatherLabel.swift": "Live Activity 锁屏那一条右上的「几点转雨」一行：缩到 0.8 不截断",
            "Widget/DrawnFigure/DrawnFigureWords.swift": "The Home Screen widget's words stand on one line each in rooms the picture leaves them (the widget's size is the system's): they grow with the text size as far as the room is high, and one too long for its room shrinks, never under 0.55, so none is cut and none meets the sun, the road or his head; that every text fits is WidgetWordsWidthTests' (25 December 2026, D-UI-25)",
            "App/Home/Scene/SceneKeyRow.swift": "The key row's three cells share the foot card's width (76 to 118 pt a cell from 320 to 440 pt screens): a label or a value that does not fit its one line shrinks, never under 0.7, instead of making the row a line higher under the picture; that every word fits at every size up to the accessibility ones is SceneKeyCellTests', and at the accessibility sizes the row has no words, the answer over the picture has them (25 December 2026)",
            "App/Home/Scene/SceneSessionRow.swift": "The session's row takes the key row's place in the foot card, at its height: its two lines (what runs, since when) keep one line each and shrink, never under 0.7, as the key row's words do; at the accessibility sizes the row has no words, the session's sentence over the picture has them (25 December 2026)",
            "App/Home/Detail/DetailBlocks.swift": "The detail pages' large number (HeroValue): its unit goes under it when the line is short, and a number alone wider than its card (six digits at the largest accessibility sizes, or under Display Zoom) shrinks just enough to stay on the card, down to 0.5, instead of breaking between its digits (9 November 2026)",
        ],
        // Bold Text (3 November 2026): a `NotebookFont` role is set through `.notebookText(_:)` or `.notebookFont(_:)`, which read it
        // for the environment's `legibilityWeight` (`NotebookFont.role(for:_:)`: one bundled face heavier). `.font(NotebookFont.…)`
        // always draws the regular face, so it stays only where the result must remain a `Text` (a word interpolated into a
        // sentence), on a face with no heavier sibling.
        ".font(NotebookFont.": [
            "App/Focus/SessionEndSheet.swift": "「Noted: Good」：评分词是插进句子里的 Text（Alegreya Sans Medium，没有更粗的随包字面）",
            "App/Focus/WalkBreakRating.swift": "分段自评后的「Noted …」：同上，插进句子里的 Text（Medium）",
        ],
        // Field Notebook 的首页（第 2 步）不再封顶：读数与会话条目可折行、整页可滚动，画在上面不被字盖住（D-UI-10 第 21 条）；
        // 只剩 Live Activity 两处（系统把高度封顶 160 pt）。The scene Home's picture fills the page instead, with the foot card over it.
        "dynamicTypeSize(...": [
            "Widget/LiveActivity/FocusActivityLockScreenView.swift": "Live Activity 锁屏那一条的高度由系统封顶 160 pt、超出从底下截掉，底下是固定高的评分小人行：字号封顶 xLarge",
            "Widget/LiveActivity/FocusIslandRegions.swift": "灵动岛展开态的高度由系统封顶 160 pt、底区是固定高的评分小人行：各区字号封顶 xLarge，与锁屏同一档",
            "App/Home/Scene/SceneSessionRow.swift": "The question on a walk (how the stretch before it felt) stands in the foot card, which may not grow into the person over it: capped at the first accessibility size; the rating at the session's end is a sheet and has no cap (25 December 2026)",
            "Widget/DrawnFigure/DrawnFigureDiagnostic.swift": "The drawn-figure widget's diagnostic line (the Internal build only since 25 December 2026; 20 November 2026, outside review W-15): capped at Large so two lines never cover most of a small widget",
        ],
    ]

    /// Picture fonts (18 November 2026): a timer glyph that is a picture, not a letter (the drawn-figure widget prototype's loop,
    /// the timer-font technique of `examples/widget-animation-mvp/`, Internal and Beta builds only). Its size is its tile's side,
    /// exactly, so it is set with `Font.custom(_:fixedSize:)` and must not follow Dynamic Type, and it is hidden from VoiceOver
    /// (no text is drawn). The only files that may write `fixedSize:`: there every `.custom(` takes `fixedSize:`, none
    /// `relativeTo:`, and the file hides its glyphs (`accessibilityHidden(true)`).
    static let pictureFontReason = "timer-font picture glyphs (the drawn loop): each glyph is a picture exactly its tile's size, so it must not scale with Dynamic Type; no text, hidden from VoiceOver"
    static let pictureFontFiles: Set<String> = ["Widget/DrawnFigure/DrawnFigureLoopView.swift"]

    /// Bold Text, every other way of writing `.font` (8 November 2026, UI review U14): a `.font(` whose argument is neither a
    /// system text style (`.font(.caption)`, which follows Bold Text by itself) nor a `NotebookFont.` role listed above sets a
    /// `Font` by another name (a variable, a property, a parameter), which may be a `NotebookFont` role that `.font` always draws
    /// in the regular face. Such a role goes through `.notebookFont(_:)` instead; the files that may still do it are listed here.
    static let fontByNameAllowances: [String: String] = [
        "Shared/Notebook/NotebookTextStyle.swift": "notebookText and notebookFont themselves: they set the role read for the weight",
    ]

    /// The argument text after each `.font(` in `code`, up to its first 16 characters.
    static func fontCallStarts(in code: String) -> [String] {
        var starts: [String] = []
        var rest = code[...]
        while let open = rest.range(of: ".font(") {
            starts.append(String(rest[open.upperBound...].prefix(16)))
            rest = rest[open.upperBound...]
        }
        return starts
    }

    /// 扫描范围里的 Swift 文件，去掉 `//` 开头的注释行（说明文字里可以提到这些写法）。
    static func scannedCode() throws -> [(path: String, code: String)] {
        try RepositorySources.swiftFiles(in: scannedFolders)
            .filter { !$0.path.hasPrefix(excludedPrefix) }
            .map { file in
                let code = file.source.split(separator: "\n", omittingEmptySubsequences: false)
                    .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                    .joined(separator: "\n")
                return (file.path, code)
            }
    }

    /// `code` 里每处 `.custom(` 调用的实参文本（到配对的右括号为止）。
    static func customCallArguments(in code: String) -> [String] {
        var calls: [String] = []
        var rest = code[...]
        while let open = rest.range(of: ".custom(") {
            var depth = 1
            var index = open.upperBound
            while index < rest.endIndex, depth > 0 {
                if rest[index] == "(" { depth += 1 }
                if rest[index] == ")" { depth -= 1 }
                index = rest.index(after: index)
            }
            calls.append(String(rest[open.upperBound..<index]))
            rest = rest[index...]
        }
        return calls
    }

    @Test("App（App/Debug 除外）、Shared、Widget 只在列出的文件里写死字号、缩字或封顶")
    func onlyAllowedFontScalingExceptions() throws {
        let files = try Self.scannedCode()
        #expect(files.contains { $0.path.hasPrefix("App/") } && files.contains { $0.path.hasPrefix("Shared/") }
            && files.contains { $0.path.hasPrefix("Widget/") })
        var violations: [String] = []
        for file in files {
            for (pattern, allowed) in Self.allowances where file.code.contains(pattern) && allowed[file.path] == nil {
                violations.append("\(file.path)：\(pattern)")
            }
        }
        #expect(violations.isEmpty, "写死字号、缩字或封顶要先在 allowances 里写明理由：\(violations)")
    }

    @Test("Every .font( outside the listed files takes a system text style or a listed NotebookFont role: no Font by another name skips Bold Text")
    func noFontByAnotherName() throws {
        var violations: [String] = []
        var live: Set<String> = []
        for file in try Self.scannedCode() {
            for start in Self.fontCallStarts(in: file.code) where !start.hasPrefix(".") && !start.hasPrefix("NotebookFont.") {
                if Self.fontByNameAllowances[file.path] == nil {
                    violations.append("\(file.path)：.font(\(start)")
                } else {
                    live.insert(file.path)
                }
            }
        }
        #expect(violations.isEmpty, "a Font by another name skips Bold Text: use .notebookFont(_:) or list the file with its reason: \(violations)")
        #expect(live == Set(Self.fontByNameAllowances.keys), "allowances no longer used: \(Set(Self.fontByNameAllowances.keys).subtracting(live))")
    }

    @Test("例外清单里的文件都还在用那种写法（删了写法就删例外，清单不留死条目）")
    func allowancesAreLive() throws {
        let files = Dictionary(uniqueKeysWithValues: try Self.scannedCode().map { ($0.path, $0.code) })
        for (pattern, allowed) in Self.allowances {
            for path in allowed.keys {
                #expect(files[path]?.contains(pattern) == true, "\(path) 不再含 \(pattern)，删掉这条例外")
            }
        }
    }

    @Test("随包字体只用 Font.custom(_:size:relativeTo:)：每处 .custom( 都带 relativeTo:，任何地方都不写 fixedSize:")
    func customFontsScaleWithDynamicType() throws {
        var calls = 0
        var pictureCalls: [String: Int] = [:]
        for file in try Self.scannedCode() {
            if Self.pictureFontFiles.contains(file.path) {
                // A picture font (see `pictureFontFiles`): fixed at its tile's size, hidden from VoiceOver.
                #expect(file.code.contains("accessibilityHidden(true)"), "\(file.path): a picture font's glyphs are hidden from VoiceOver")
                for arguments in Self.customCallArguments(in: file.code) {
                    pictureCalls[file.path, default: 0] += 1
                    #expect(arguments.contains("fixedSize:") && !arguments.contains("relativeTo:"), "\(file.path)：.custom(\(arguments))")
                }
                continue
            }
            #expect(!file.code.contains("fixedSize:"), "\(file.path)：Font.custom(_:fixedSize:) 不随 Dynamic Type 变")
            for arguments in Self.customCallArguments(in: file.code) {
                calls += 1
                #expect(arguments.contains("relativeTo:"), "\(file.path)：.custom(\(arguments)) 缺 relativeTo:")
            }
        }
        #expect(calls > 0, "NotebookFont.swift 里应有 Font.custom(_:size:relativeTo:)")
        #expect(Set(pictureCalls.keys) == Self.pictureFontFiles, "picture-font files without a picture font: \(pictureCalls)")
    }
}
