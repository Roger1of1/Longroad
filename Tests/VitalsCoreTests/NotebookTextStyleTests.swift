import Foundation
import Testing

/// Field Notebook 的字样（计划 2026-10-10 第 5 节第 1b 步）：`Shared/Notebook/NotebookTextStyle.swift` 的每个字样取 `NotebookFont`
/// 的一个字体角色，字距与行距用 `@ScaledMetric(relativeTo:)` 按同一个文字样式缩放。两处各写一遍文字样式（字号只许在 `NotebookFont.swift`，
/// 源码守门 `DynamicTypeSourceGuardTests`），这里在云端核对它们一致：大字号下字与字距、行距按同一个比例放大。
/// 读源码（app 与 widget 的 Swift 只在 Mac 上编），格式是两个文件现在的写法：`static var <角色>: Font { face(…, relativeTo: .<样式>) }`、
/// `case .<字样>, .<字样>: NotebookFont.<角色>`、`case .<字样>: .<样式>`。
@Suite("源码：Field Notebook 字样与字体角色的文字样式一致")
struct NotebookTextStyleTests {

    static let fontSource = "Shared/Notebook/NotebookFont.swift"
    static let styleSource = "Shared/Notebook/NotebookTextStyle.swift"

    static func source(_ path: String) throws -> String {
        try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
    }

    static func matches(_ pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).map { match in
            (1..<match.numberOfRanges).map { index in
                Range(match.range(at: index), in: text).map { String(text[$0]) } ?? ""
            }
        }
    }

    /// `NotebookFont` 的角色 → 文字样式。
    static func fontRoles() throws -> [String: String] {
        let pairs = matches(#"static var (\w+): Font \{ face\(\.\w+, size: [0-9.]+, relativeTo: \.(\w+)\) \}"#, in: try source(fontSource))
        return Dictionary(pairs.map { ($0[0], $0[1]) }, uniquingKeysWith: { first, _ in first }).merging(try liningRoles()) { first, _ in first }
    }

    /// `NotebookFont`'s lining-figure roles (`static var <role>: LiningRole { LiningRole(.<face>, size: …, relativeTo: .<style>) }`,
    /// Home's upright type, D-UI-14) → text style.
    static func liningRoles() throws -> [String: String] {
        let pattern = #"static var (\w+): LiningRole \{ LiningRole\(\.\w+, size: [0-9.]+, relativeTo: \.(\w+)\) \}"#
        let pairs = matches(pattern, in: try source(fontSource))
        return Dictionary(pairs.map { ($0[0], $0[1]) }, uniquingKeysWith: { first, _ in first })
    }

    /// The role a `font` arm names: `NotebookFont.<role>`, or `NotebookFont.<role>.font` for a lining-figure role.
    static func role(ofFontArm arm: String) -> String {
        guard arm.hasPrefix("NotebookFont.") else { return "" }
        let name = String(arm.dropFirst("NotebookFont.".count))
        return name.hasSuffix(".font") ? String(name.dropLast(".font".count)) : name
    }

    /// 一个计算属性里 `switch self` 的各分支：字样 → 分支右边的文本。
    static func switchArms(of property: String, in text: String) -> [String: String] {
        guard let start = text.range(of: "var \(property):") else { return [:] }
        let rest = text[start.upperBound...]
        let end = rest.range(of: "\n    }\n").map(\.lowerBound) ?? rest.endIndex
        var arms: [String: String] = [:]
        for row in matches(#"case ((?:\.\w+, )*\.\w+): ([^\n]+)"#, in: String(rest[..<end])) {
            for name in row[0].split(separator: ",") {
                arms[name.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "."))] = row[1]
            }
        }
        return arms
    }

    /// 枚举声明里的 case（到第一个计算属性为止）。
    static func styleCases(in text: String) -> [String] {
        guard let start = text.range(of: "enum NotebookTextStyle"), let end = text.range(of: "var font: Font") else { return [] }
        return matches(#"(?m)^    case (\w+)$"#, in: String(text[start.upperBound..<end.lowerBound])).map { $0[0] }
    }

    @Test("每个字样都映射到一个存在的字体角色，字距与行距按那个角色的文字样式缩放")
    func scaledMetricsFollowTheFontRole() throws {
        let roles = try Self.fontRoles()
        let text = try Self.source(Self.styleSource)
        let cases = Self.styleCases(in: text)
        let fonts = Self.switchArms(of: "font", in: text)
        let styles = Self.switchArms(of: "relativeTo", in: text)
        #expect(!roles.isEmpty && !cases.isEmpty, "没解析出 NotebookFont 的角色或 NotebookTextStyle 的 case（写法变了就改这里的正则）")
        #expect(Set(fonts.keys) == Set(cases), "font 的分支与 case 不一致：\(Set(cases).symmetricDifference(fonts.keys))")
        #expect(Set(styles.keys) == Set(cases), "relativeTo 的分支与 case 不一致：\(Set(cases).symmetricDifference(styles.keys))")
        for name in cases {
            let arm = fonts[name] ?? ""
            let role = Self.role(ofFontArm: arm)
            let fontStyle = try #require(roles[role], "\(name)：\(arm) 不是 NotebookFont 里的角色")
            #expect(styles[name] == "." + fontStyle, "\(name)：字体角色 \(role) 随 .\(fontStyle) 缩放，字距与行距却按 \(styles[name] ?? "?")")
        }
    }

    /// Every role's size at the default text size (`static var <role>: Font { face(…, size: <n>, …) }` and the lining roles).
    static func roleSizes() throws -> [String: Double] {
        let pattern = #"static var (\w+): (?:Font|LiningRole) \{ (?:face|LiningRole)\(\.\w+, size: ([0-9.]+), relativeTo: \.\w+\) \}"#
        let pairs = matches(pattern, in: try source(fontSource))
        return Dictionary(pairs.compactMap { pair in Double(pair[1]).map { (pair[0], $0) } }, uniquingKeysWith: { first, _ in first })
    }

    /// Apple's minimum text size is 11 pt at the default text size (Human Interface Guidelines, Typography). The time stamps were
    /// 10.5 pt, the mock's size, until 3 November 2026; every role now starts at 11 or more and grows with Dynamic Type.
    @Test("Every NotebookFont role is at least 11 pt at the default text size")
    func rolesAreAtLeastElevenPoints() throws {
        let sizes = try Self.roleSizes()
        let roles = try Self.fontRoles()
        #expect(!sizes.isEmpty && Set(sizes.keys) == Set(roles.keys), "Sizes parsed for \(sizes.count) of \(roles.count) roles (adjust the pattern if the layout changed)")
        for (role, size) in sizes.sorted(by: { $0.key < $1.key }) {
            #expect(size >= 11, "\(role): \(size) pt is below Apple's 11-pt minimum")
        }
    }

    /// Bold Text: the modifiers that set a role read it for the environment's `legibilityWeight` (`NotebookFont.role(for:_:)`),
    /// and the face lookup takes the heavier face inside that scope. Source check: the app's Swift builds only on the Mac.
    @Test("Bold Text: notebookText, notebookFont and notebookLine read their role for the legibility weight, and the face follows it")
    func boldTextReachesTheFaces() throws {
        let style = try Self.source(Self.styleSource)
        let font = try Self.source(Self.fontSource)
        // Every modifier of the file: NotebookTextModifier, NotebookFontModifier and, since 25 December 2026, NotebookLineModifier (the
        // widget's words). A fourth has to read it too.
        let modifiers: Int = style.components(separatedBy: ": ViewModifier {").count - 1
        #expect(modifiers == 3)
        #expect(style.components(separatedBy: "@Environment(\\.legibilityWeight)").count - 1 == modifiers, "each reads the legibility weight")
        #expect(style.components(separatedBy: "NotebookFont.role(for: legibilityWeight").count - 1 == modifiers,
                "each reads its role through NotebookFont.role(for:_:)")
        #expect(font.contains("Font.custom(face.legible(bold: boldText).rawValue"), "face(_:size:relativeTo:) takes the Bold Text face")
        // Since 8 November 2026 the Bold Text face is the key of the lining fonts made once (`LiningRole.Made.Key`, UI review U13).
        #expect(font.contains("Made.Key(face: face.legible(bold: NotebookFont.boldText)"), "the lining roles take the Bold Text face")
    }

    /// A style drawn with lining figures (`NotebookTextStyle.lining`) names the same lining role as its `font`, and every style whose
    /// `font` is a lining role draws it with lining figures: `NotebookTextModifier` scales the role's size with the style's text
    /// style, which the test above ties to the role's.
    @Test("Every style on a lining-figure role is drawn with lining figures, from the same role")
    func liningStylesUseTheirFontRole() throws {
        let liningRoles = try Self.liningRoles()
        let text = try Self.source(Self.styleSource)
        let fonts = Self.switchArms(of: "font", in: text)
        let lining = Self.switchArms(of: "lining", in: text).filter { $0.value != "nil" }
        #expect(!liningRoles.isEmpty && !lining.isEmpty, "No lining roles or lining arms parsed (adjust the patterns if the layout changed)")
        let onLiningRoles = Set(fonts.filter { liningRoles[Self.role(ofFontArm: $0.value)] != nil }.keys)
        #expect(onLiningRoles == Set(lining.keys), "Styles on a lining role and styles with a lining arm differ: \(onLiningRoles.symmetricDifference(lining.keys))")
        for (name, arm) in lining {
            #expect(fonts[name] == arm + ".font", "\(name): lining \(arm) but font \(fonts[name] ?? "?")")
        }
    }
}
