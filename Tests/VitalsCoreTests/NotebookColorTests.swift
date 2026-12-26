import Foundation
import Testing

/// Field Notebook 的颜色令牌（D-UI-9；D-UI-10 第 20 条；计划 2026-10-10 第 5 节第 1b 步）：令牌表 `tools/notebook-icons/tokens.json`、
/// 生成的 `Shared/Notebook.xcassets/NotebookColor/*.colorset` 与 `Shared/Notebook/NotebookColor.swift` 的枚举三者一一对应、值相同；
/// 文档里说的字与底的对比度在浅、深与「增强对比度」四种外观下都成立（WCAG 2 相对亮度；半透明的令牌先按 sRGB 叠到底色上，
/// 与样稿的 `contrast.py` 同一算法）。生成物与生成器逐字节一致由 `build.py --check` 守（云端自查先跑它）。
@Suite("资产：Field Notebook 颜色令牌与对比度")
struct NotebookColorTests {

    static let tokensPath = "tools/notebook-icons/tokens.json"
    static let folder = "Shared/Notebook.xcassets/NotebookColor"
    static let accentPath = "Shared/Notebook.xcassets/AccentColor.colorset/Contents.json"
    static let enumSource = "Shared/Notebook/NotebookColor.swift"

    // MARK: - 令牌表与 colorset 的形状

    struct TokenTable: Decodable {
        struct Token: Decodable {
            let name: String
            let light: String
            let dark: String
            let lightHigh: String?
            let darkHigh: String?
            let css: String
            let role: String
            let why: String?
        }
        let accent: String
        let tokens: [Token]
    }

    struct Colorset: Decodable {
        struct Entry: Decodable {
            struct Appearance: Decodable, Equatable {
                let appearance: String
                let value: String
            }
            struct Value: Decodable {
                let colorSpace: String
                let components: [String: String]
                enum CodingKeys: String, CodingKey {
                    case colorSpace = "color-space"
                    case components
                }
            }
            let appearances: [Appearance]?
            let color: Value
            let idiom: String
        }
        let colors: [Entry]
    }

    /// sRGB 的一个颜色：通道 0–255，不透明度 0–1。
    struct RGBA: Equatable, CustomStringConvertible {
        let red: Double
        let green: Double
        let blue: Double
        let alpha: Double

        var description: String { "rgba(\(red), \(green), \(blue), \(alpha))" }

        /// 叠到不透明的底色上（sRGB 里线性插值，同浏览器与样稿的 `contrast.py`）。
        func over(_ base: RGBA) -> RGBA {
            RGBA(red: alpha * red + (1 - alpha) * base.red, green: alpha * green + (1 - alpha) * base.green,
                 blue: alpha * blue + (1 - alpha) * base.blue, alpha: 1)
        }

        /// WCAG 2 相对亮度（只对不透明色有意义）。
        var luminance: Double {
            func linear(_ channel: Double) -> Double {
                let c = channel / 255
                return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }
    }

    /// 四种外观：浅、深，以及各自的「增强对比度」（表里没给 high 值的令牌沿用普通值）。
    enum Appearance: String, CaseIterable {
        case light, dark, lightHigh, darkHigh
    }

    static func url(_ path: String) -> URL {
        RepositorySources.root.appendingPathComponent(path)
    }

    static func table() throws -> TokenTable {
        try JSONDecoder().decode(TokenTable.self, from: Data(contentsOf: url(tokensPath)))
    }

    static func colorset(at path: String) throws -> Colorset {
        try JSONDecoder().decode(Colorset.self, from: Data(contentsOf: url(path)))
    }

    /// 令牌表的写法：`#RRGGBB`（大写）或 `rgba(r,g,b,a)`；不合写法返回 nil。
    static func parse(_ text: String) -> RGBA? {
        if text.hasPrefix("#"), text.count == 7, text == text.uppercased() {
            let hex = text.dropFirst()
            let channels = stride(from: 0, to: 6, by: 2).compactMap { offset -> Double? in
                let start = hex.index(hex.startIndex, offsetBy: offset)
                return UInt8(hex[start..<hex.index(start, offsetBy: 2)], radix: 16).map(Double.init)
            }
            guard channels.count == 3 else { return nil }
            return RGBA(red: channels[0], green: channels[1], blue: channels[2], alpha: 1)
        }
        guard text.hasPrefix("rgba("), text.hasSuffix(")") else { return nil }
        let parts = text.dropFirst("rgba(".count).dropLast().split(separator: ",").map(String.init)
        guard parts.count == 4, let red = UInt8(parts[0]), let green = UInt8(parts[1]), let blue = UInt8(parts[2]),
              let alpha = Double(parts[3]), (0...1).contains(alpha) else { return nil }
        return RGBA(red: Double(red), green: Double(green), blue: Double(blue), alpha: alpha)
    }

    /// colorset 一条的颜色：通道写成 `0xF4`，不透明度写成 `1.000`。
    static func parse(_ value: Colorset.Entry.Value) -> RGBA? {
        func channel(_ key: String) -> Double? {
            guard let text = value.components[key], text.hasPrefix("0x") else { return nil }
            return UInt8(text.dropFirst(2), radix: 16).map(Double.init)
        }
        guard value.colorSpace == "srgb", value.components.count == 4, let red = channel("red"), let green = channel("green"),
              let blue = channel("blue"), let alpha = value.components["alpha"].flatMap(Double.init) else { return nil }
        return RGBA(red: red, green: green, blue: blue, alpha: alpha)
    }

    /// 令牌在某种外观下的值。
    static func value(_ token: TokenTable.Token, _ appearance: Appearance) -> RGBA? {
        switch appearance {
        case .light: parse(token.light)
        case .dark: parse(token.dark)
        case .lightHigh: parse(token.lightHigh ?? token.light)
        case .darkHigh: parse(token.darkHigh ?? token.dark)
        }
    }

    /// colorset 的各条按外观归类：任意（浅）、深、增强对比度（浅）、深 + 增强对比度。认不出的外观组合返回 nil。
    static func appearance(of entry: Colorset.Entry) -> Appearance? {
        let dark = Colorset.Entry.Appearance(appearance: "luminosity", value: "dark")
        let high = Colorset.Entry.Appearance(appearance: "contrast", value: "high")
        switch entry.appearances ?? [] {
        case []: return .light
        case [dark]: return .dark
        case [high]: return .lightHigh
        case [dark, high]: return .darkHigh
        default: return nil
        }
    }

    /// `NotebookColor` 的 case：（case 名，rawValue）。没写 rawValue 的就是 case 名本身。
    static func enumCases() throws -> [(name: String, raw: String)] {
        let source = try String(contentsOf: url(enumSource), encoding: .utf8)
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let start = lines.firstIndex(where: { $0.hasPrefix("enum NotebookColor:") }) else { return [] }
        var cases: [(name: String, raw: String)] = []
        for line in lines[(start + 1)...] {
            if line == "}" { break }
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("case ") else { continue }
            let parts = trimmed.dropFirst("case ".count).split(separator: "=", maxSplits: 1)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            let raw = parts.count == 2 ? parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"")) : parts[0]
            cases.append((parts[0], raw))
        }
        return cases
    }

    // MARK: - 表 ⇔ colorset ⇔ 枚举

    @Test("令牌表：名字合规则、不重名；每个颜色合写法；增强对比度浅深成对；accent 指向钢笔蓝")
    func tableIsWellFormed() throws {
        let table = try Self.table()
        let names = table.tokens.map(\.name)
        #expect(!names.isEmpty)
        #expect(Set(names).count == names.count, "令牌重名：\(names)")
        #expect(table.accent == "pen", "app 的强调色是钢笔蓝（D-UI-9：钢笔蓝只标能点的或 app 替你标的）")
        for token in table.tokens {
            #expect(token.name.range(of: "^[a-z]+(-[a-z0-9]+)*$", options: .regularExpression) != nil, "令牌名：\(token.name)")
            for appearance in Appearance.allCases {
                #expect(Self.value(token, appearance) != nil, "\(token.name)：\(appearance) 的值不合写法")
            }
            #expect((token.lightHigh == nil) == (token.darkHigh == nil), "\(token.name)：增强对比度要浅、深一起给")
            #expect(!token.css.isEmpty && !token.role.isEmpty, "\(token.name)：要写样稿出处与用途")
        }
        // 样稿里没有深色值、由推导得来的令牌要写明推导（D-UI-10 第 20 条）。
        for name in ["rust", "edge", "card-rule", "piece-fringe"] {
            #expect(table.tokens.first { $0.name == name }?.why?.isEmpty == false, "\(name)：深色值怎么推出来的要写在 why 里")
        }
    }

    @Test("NotebookColor 的 case 与令牌一一对应：rawValue 就是令牌名，case 名是它的小驼峰")
    func enumMatchesTable() throws {
        let cases = try Self.enumCases()
        let names = try Self.table().tokens.map(\.name)
        #expect(!cases.isEmpty, "\(Self.enumSource) 里没解析出 case")
        #expect(cases.map(\.raw).sorted() == names.sorted(), "枚举与令牌表不一致：\(cases.map(\.raw)) / \(names)")
        for (name, raw) in cases {
            #expect(name == NotebookMarkCatalogTests.camelCase(raw), "case \(name) 应命名为 \(NotebookMarkCatalogTests.camelCase(raw))")
        }
    }

    @Test("colorset：文件夹带 provides-namespace；每个令牌一个、不多不少；浅深（与增强对比度）各一条，值与令牌表相同")
    func colorsetsMatchTable() throws {
        let folder = try JSONDecoder().decode(NotebookMarkCatalogTests.CatalogContents.self,
                                              from: Data(contentsOf: Self.url("\(Self.folder)/Contents.json")))
        #expect(folder.properties?.providesNamespace == true, "NotebookColor 文件夹要带 provides-namespace（资产名 NotebookColor/<name>）")
        let table = try Self.table()
        let colorsets = try FileManager.default.contentsOfDirectory(atPath: Self.url(Self.folder).path)
            .filter { $0.hasSuffix(".colorset") }
            .map { String($0.dropLast(".colorset".count)) }
        #expect(colorsets.sorted() == table.tokens.map(\.name).sorted(), "colorset 与令牌表不一致；运行 python3 tools/notebook-icons/build.py")
        for token in table.tokens {
            let colorset = try Self.colorset(at: "\(Self.folder)/\(token.name).colorset/Contents.json")
            try Self.expectColorset(colorset, matches: token)
        }
    }

    @Test("AccentColor（app 的全局强调色）就是钢笔蓝那个令牌")
    func accentIsPen() throws {
        let table = try Self.table()
        let pen = try #require(table.tokens.first { $0.name == table.accent })
        try Self.expectColorset(try Self.colorset(at: Self.accentPath), matches: pen)
    }

    static func expectColorset(_ colorset: Colorset, matches token: TokenTable.Token) throws {
        var seen: [Appearance: RGBA] = [:]
        for entry in colorset.colors {
            #expect(entry.idiom == "universal", "\(token.name)：idiom \(entry.idiom)")
            let kind = try #require(appearance(of: entry), "\(token.name)：认不出的外观 \(String(describing: entry.appearances))")
            #expect(seen[kind] == nil, "\(token.name)：\(kind) 出现两次")
            seen[kind] = parse(entry.color)
        }
        var expected: Set<Appearance> = [.light, .dark]
        if token.lightHigh != nil { expected.formUnion([.lightHigh, .darkHigh]) }
        #expect(Set(seen.keys) == expected, "\(token.name)：外观 \(seen.keys.map(\.rawValue).sorted())")
        for appearance in expected {
            #expect(seen[appearance] == value(token, appearance), "\(token.name)：\(appearance) 的 colorset 值与令牌表不同")
        }
    }

    // MARK: - 对比度

    /// 一对颜色：`foreground` 叠在 `layers`（从下往上；第一层必须不透明）上。
    struct Pair {
        let foreground: String
        let layers: [String]
        let minimum: Double
        let reason: String
    }

    /// 正文与按钮字 4.5:1（WCAG AA）；控件外框、条形图的填充 3:1（WCAG 1.4.11）。
    static let pairs: [Pair] = {
        var pairs: [Pair] = []
        for text in ["ink", "ink-2", "ink-3", "pen", "rust"] {
            for surface in ["paper", "sheet"] {
                pairs.append(Pair(foreground: text, layers: [surface], minimum: 4.5, reason: "字在纸与弹层上"))
            }
        }
        for wash in ["wash-clear", "wash-cloud", "wash-rain"] {
            pairs.append(Pair(foreground: "ink", layers: [wash], minimum: 4.5, reason: "天气色块上的小型大写字"))
        }
        pairs.append(Pair(foreground: "ink-2", layers: ["wash-band"], minimum: 4.5, reason: "范围带与底槽上的次要字"))
        for surface in ["paper", "sheet"] {
            pairs.append(Pair(foreground: "pen", layers: [surface, "pen-wash"], minimum: 4.5, reason: "钢笔色按钮按下时的字"))
            pairs.append(Pair(foreground: "pen", layers: [surface, "pen-wash-strong"], minimum: 4.5, reason: "整行按下时的钢笔色字"))
            // 整行按下时 ink-3 的时间戳降到约 4.3:1（样稿同值）：按下只是手指按着的一瞬，不算在内。
            pairs.append(Pair(foreground: "ink", layers: [surface, "pen-wash-strong"], minimum: 4.5, reason: "整行按下时的正文"))
            pairs.append(Pair(foreground: "ink", layers: [surface, "ink-wash"], minimum: 4.5, reason: "墨色图标按钮按下时"))
            pairs.append(Pair(foreground: "edge", layers: [surface], minimum: 3, reason: "控件的印刷外框（非文字）"))
        }
        pairs.append(Pair(foreground: "pen", layers: ["wash-band"], minimum: 3, reason: "条形图的钢笔色填充（非文字）"))
        // The cards of D-UI-15 v3 carry the information on Home and the detail pages: the text inks on them, and the pressed
        // states of what sits on them (Start focus's outline and "How do you feel?" on pen wash, a Notes entry on the stronger
        // wash). ink-3 marks only on a card (README v3 "Contrast": drawn marks, 3:1); its text stays on the pad and the sheet.
        for text in ["ink", "ink-2", "pen"] {
            pairs.append(Pair(foreground: text, layers: ["piece"], minimum: 4.5, reason: "text on a card"))
        }
        pairs.append(Pair(foreground: "ink-3", layers: ["piece"], minimum: 3, reason: "drawn marks on a card (non-text)"))
        pairs.append(Pair(foreground: "pen", layers: ["piece", "pen-wash"], minimum: 4.5, reason: "a pressed pen button on a card"))
        pairs.append(Pair(foreground: "pen", layers: ["piece", "pen-wash-strong"], minimum: 4.5, reason: "a pressed entry's pen text"))
        pairs.append(Pair(foreground: "ink", layers: ["piece", "pen-wash-strong"], minimum: 4.5, reason: "a pressed entry's text"))
        for text in ["pen", "ink-2"] {
            pairs.append(Pair(foreground: text, layers: ["pen-chosen"], minimum: 4.5, reason: "the chosen cell of the scene Home's foot card"))
        }
        pairs.append(Pair(foreground: "ink-2", layers: ["paper", "grid"], minimum: 4.5, reason: "secondary text where a grid line crosses the pad"))
        // The tiles before the readings in Details (D-UI-30): their icons in ink, and in the third ink while a reading is not there.
        for ground in ["tile-sky-top", "tile-sky-foot", "tile-sand-top", "tile-sand-foot", "tile-rose-top", "tile-rose-foot"] {
            pairs.append(Pair(foreground: "ink", layers: [ground], minimum: 4.5, reason: "a reading's icon on its tile"))
        }
        pairs.append(Pair(foreground: "ink-3", layers: ["rule"], minimum: 3, reason: "the icon of a reading that is not there yet (non-text)"))
        return pairs
    }()

    static func ratio(_ a: RGBA, _ b: RGBA) -> Double {
        let (high, low) = a.luminance > b.luminance ? (a.luminance, b.luminance) : (b.luminance, a.luminance)
        return (high + 0.05) / (low + 0.05)
    }

    @Test("对比度：字与底 ≥ 4.5:1、控件外框与条形填充 ≥ 3:1，浅、深与增强对比度四种外观都成立")
    func documentedPairsMeetContrast() throws {
        let tokens = Dictionary(uniqueKeysWithValues: try Self.table().tokens.map { ($0.name, $0) })
        for pair in Self.pairs {
            for appearance in Appearance.allCases {
                let layers = try pair.layers.map { name in try #require(tokens[name].flatMap { Self.value($0, appearance) }, "令牌 \(name)") }
                let base = try #require(layers.first)
                #expect(base.alpha == 1, "\(pair.layers[0]) 作底色要不透明")
                let background = layers.dropFirst().reduce(base) { $1.over($0) }
                let foreground = try #require(tokens[pair.foreground].flatMap { Self.value($0, appearance) }, "令牌 \(pair.foreground)").over(background)
                let ratio = Self.ratio(foreground, background)
                #expect(ratio >= pair.minimum,
                        "\(appearance)：\(pair.foreground) 在 \(pair.layers.joined(separator: " + ")) 上 \(String(format: "%.2f", ratio)):1 < \(pair.minimum)（\(pair.reason)）")
            }
        }
    }

    @Test("A card's soft fringe is the card colour at the fringe opacity (D-UI-15 v3: .5 in both appearances)")
    func fringeIsTheCardColour() throws {
        let tokens = Dictionary(uniqueKeysWithValues: try Self.table().tokens.map { ($0.name, $0) })
        for (appearance, opacity) in [(Appearance.light, 0.5), (.dark, 0.5)] {
            let piece = try #require(tokens["piece"].flatMap { Self.value($0, appearance) })
            let fringe = try #require(tokens["piece-fringe"].flatMap { Self.value($0, appearance) })
            #expect(piece.alpha == 1, "\(appearance): the card is opaque")
            #expect(RGBA(red: fringe.red, green: fringe.green, blue: fringe.blue, alpha: 1) == piece, "\(appearance): fringe colour")
            #expect(fringe.alpha == opacity, "\(appearance): fringe opacity")
        }
    }

    @Test("页边线：夜里的线色对夜纸 3.6:1（night 页「visible at 3.6:1」，按不透明的线色算）；增强对比度把 ink-3 抬到 ink-2、edge 抬到不透明")
    func documentedLineContrastAndHighContrast() throws {
        let tokens = Dictionary(uniqueKeysWithValues: try Self.table().tokens.map { ($0.name, $0) })
        let margin = try #require(tokens["margin"].flatMap { Self.value($0, .dark) })
        let paper = try #require(tokens["paper"].flatMap { Self.value($0, .dark) })
        let opaque = RGBA(red: margin.red, green: margin.green, blue: margin.blue, alpha: 1)
        #expect(Self.ratio(opaque, paper) >= 3.5, "深色页边线的线色对纸 \(Self.ratio(opaque, paper))")
        #expect(tokens["ink-3"]?.lightHigh == tokens["ink-2"]?.light && tokens["ink-3"]?.darkHigh == tokens["ink-2"]?.dark)
        #expect(tokens["edge"].flatMap { Self.value($0, .lightHigh) }?.alpha == 1 && tokens["edge"].flatMap { Self.value($0, .darkHigh) }?.alpha == 1)
    }
}
