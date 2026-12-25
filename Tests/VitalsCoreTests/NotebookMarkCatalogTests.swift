import Foundation
import Testing

/// Field Notebook 的记号目录（D-UI-9；计划 2026-10-10 第 5 节第 1a 步）：`tools/notebook-icons/build.py` 生成的
/// `Shared/Notebook.xcassets/Notebook/`、`Shared/Notebook/NotebookMark.swift` 的枚举、生成器的 `registry.json` 三者一一对应
/// （不留死资产、不缺资产）；每个 imageset 是模板矢量，SVG 只用约定的轮廓（一个 `<g fill>`、只有 `<path>`、命令只有 M Q C Z）。
/// 生成物与生成器逐字节一致由 `build.py --check` 守（云端自查 `tools/linux-check/run.sh` 先跑它）；这里守 Swift 侧看得到的契约。
@Suite("资产：Field Notebook 记号目录与 NotebookMark")
struct NotebookMarkCatalogTests {

    static let catalog = "Shared/Notebook.xcassets"
    static let folder = "Shared/Notebook.xcassets/Notebook"
    static let enumSource = "Shared/Notebook/NotebookMark.swift"
    static let registryPath = "tools/notebook-icons/registry.json"

    /// Live Activity 与灵动岛要用、所以登记了 widget 的记号（专注样稿；D-UI-10 第 1 条：资产因此放 `Shared/`）; `timer` and `end` are the still
    /// Home Screen widget's focus button's.
    static let widgetMarks: Set<String> = [
        "weather-clear", "weather-cloudy", "weather-rain", "check", "ring-tall", "timer", "end",
        "figure-rate-drag", "figure-rate-tired", "figure-rate-okay", "figure-rate-good", "figure-rate-full",
        "figure-pose-stand", "figure-pose-read", "figure-pose-walk", "figure-pose-run",
    ]

    struct CatalogContents: Decodable {
        struct Image: Decodable {
            let filename: String?
            let idiom: String?
        }
        struct Properties: Decodable {
            let providesNamespace: Bool?
            let preservesVector: Bool?
            let renderingIntent: String?
            enum CodingKeys: String, CodingKey {
                case providesNamespace = "provides-namespace"
                case preservesVector = "preserves-vector-representation"
                case renderingIntent = "template-rendering-intent"
            }
        }
        let images: [Image]?
        let properties: Properties?
    }

    struct Registry: Decodable {
        struct Entry: Decodable {
            let name: String
            let group: String
            let grid: [Int]
            let scale: Double
            let targets: [String]
            let origin: String
            let strokes: Int
            let seeds: [Int]
        }
        let marks: [Entry]
    }

    /// 一个 SVG 的尺寸与每笔的路径。
    struct SVG {
        let width: Int
        let height: Int
        let paths: [String]
    }

    static func url(_ path: String) -> URL {
        RepositorySources.root.appendingPathComponent(path)
    }

    static func decode<T: Decodable>(_ type: T.Type, _ path: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(contentsOf: url(path)))
    }

    /// 目录里的 imageset 名（去掉 `.imageset`），排序。
    static func imagesetNames() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: url(folder).path)
            .filter { $0.hasSuffix(".imageset") }
            .map { String($0.dropLast(".imageset".count)) }
            .sorted()
    }

    /// `NotebookMark` 的 case：（case 名，rawValue）。没写 rawValue 的就是 case 名本身；反引号去掉（`` `import` ``）。
    static func enumCases() throws -> [(name: String, raw: String)] {
        let source = try String(contentsOf: url(enumSource), encoding: .utf8)
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let start = lines.firstIndex(where: { $0.hasPrefix("enum NotebookMark:") }) else { return [] }
        var cases: [(name: String, raw: String)] = []
        for line in lines[(start + 1)...] {
            if line == "}" { break }
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("case ") else { continue }
            let parts = trimmed.dropFirst("case ".count).split(separator: "=", maxSplits: 1)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            let name = parts[0].replacingOccurrences(of: "`", with: "")
            let raw = parts.count == 2 ? parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"")) : name
            cases.append((name, raw))
        }
        return cases
    }

    /// 资产名 → case 名：连字符分段的小驼峰（`weather-clear` → `weatherClear`）。
    static func camelCase(_ raw: String) -> String {
        let parts = raw.split(separator: "-").map(String.init)
        guard let first = parts.first else { return raw }
        return first + parts.dropFirst().map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
    }

    /// 按生成器的轮廓解析 SVG；不合轮廓（多余的元素、属性、命令）就返回 nil。
    static func parseSVG(_ text: String) -> SVG? {
        let head = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\""
        let group = "<g fill=\"#000000\">"
        let tail = "</g></svg>\n"
        guard text.hasPrefix(head), text.hasSuffix(tail), let open = text.range(of: group) else { return nil }
        // `W" height="H" viewBox="0 0 W H">`
        let attributes = text[text.index(text.startIndex, offsetBy: head.count)..<open.lowerBound].split(separator: "\"", omittingEmptySubsequences: false)
        guard attributes.count == 6, attributes[1] == " height=", attributes[3] == " viewBox=", attributes[5] == ">",
              let width = Int(attributes[0]), let height = Int(attributes[2]), String(attributes[4]) == "0 0 \(width) \(height)" else { return nil }
        let body = String(text[open.upperBound..<text.index(text.endIndex, offsetBy: -tail.count)])
        let pieces = body.components(separatedBy: "<path d=\"")
        guard pieces.first == "", pieces.count > 1 else { return nil }
        let allowed = Set("MQCZ0123456789 .-")
        var paths: [String] = []
        for piece in pieces.dropFirst() {
            guard piece.hasSuffix("\"/>") else { return nil }
            let d = String(piece.dropLast(3))
            guard d.hasPrefix("M"), d.hasSuffix("Z"), d.allSatisfy({ allowed.contains($0) }) else { return nil }
            paths.append(d)
        }
        return SVG(width: width, height: height, paths: paths)
    }

    static func svg(named name: String) throws -> SVG? {
        parseSVG(try String(contentsOf: url("\(folder)/\(name).imageset/\(name).svg"), encoding: .utf8))
    }

    // MARK: - 枚举 ⇔ imageset

    @Test("NotebookMark 的 case 与 imageset 一一对应：rawValue 就是资产名、不重名，case 名是资产名的小驼峰")
    func enumMatchesImagesets() throws {
        let cases = try Self.enumCases()
        let imagesets = try Self.imagesetNames()
        #expect(!cases.isEmpty, "\(Self.enumSource) 里没解析出 case")
        #expect(!imagesets.isEmpty, "\(Self.folder) 里没有 imageset；运行 python3 tools/notebook-icons/build.py")
        let raws = cases.map(\.raw)
        #expect(Set(raws).count == raws.count, "rawValue 重复：\(raws)")
        let missingAssets = Set(raws).subtracting(imagesets).sorted()
        let missingCases = Set(imagesets).subtracting(raws).sorted()
        #expect(missingAssets.isEmpty, "枚举里有、目录里没有的记号：\(missingAssets)")
        #expect(missingCases.isEmpty, "目录里有、枚举里没有的记号（死资产或漏了 case）：\(missingCases)")
        for (name, raw) in cases {
            #expect(name == Self.camelCase(raw), "case \(name) 应命名为 \(Self.camelCase(raw))（资产名 \(raw) 的小驼峰）")
        }
    }

    // MARK: - imageset 与 SVG

    @Test("目录：文件夹带 provides-namespace；每个 imageset 只有 Contents.json 与同名 svg，模板渲染、保留矢量")
    func imagesetsAreTemplateVectors() throws {
        let root = try Self.decode(CatalogContents.self, "\(Self.catalog)/Contents.json")
        #expect(root.images == nil)
        let folder = try Self.decode(CatalogContents.self, "\(Self.folder)/Contents.json")
        #expect(folder.properties?.providesNamespace == true, "Notebook 文件夹要带 provides-namespace（资产名 Notebook/<name>）")
        for name in try Self.imagesetNames() {
            let directory = "\(Self.folder)/\(name).imageset"
            // 隐藏文件除外（Mac 的 Finder 会留下 `.DS_Store`，它不进仓库）。
            let files = try FileManager.default.contentsOfDirectory(atPath: Self.url(directory).path).filter { !$0.hasPrefix(".") }.sorted()
            #expect(files == ["Contents.json", "\(name).svg"], "\(directory) 的文件：\(files)")
            let contents = try Self.decode(CatalogContents.self, "\(directory)/Contents.json")
            #expect(contents.images?.count == 1, "\(name)：应恰好一张图")
            #expect(contents.images?.first?.filename == "\(name).svg", "\(name)：文件名应是 \(name).svg")
            #expect(contents.images?.first?.idiom == "universal", "\(name)：idiom 应是 universal")
            #expect(contents.properties?.renderingIntent == "template", "\(name)：要模板渲染（颜色跟令牌）")
            #expect(contents.properties?.preservesVector == true, "\(name)：要保留矢量")
        }
    }

    @Test("SVG 轮廓：根 svg 的宽高与 viewBox 一致，一个 g fill=#000000，只有 path，路径只用 M Q C Z（没有圆弧、use、style、transform）")
    func svgsFollowTheProfile() throws {
        for name in try Self.imagesetNames() {
            let svg = try Self.svg(named: name)
            #expect(svg != nil, "\(name).svg 不合生成器的轮廓（手改过？运行 python3 tools/notebook-icons/build.py）")
        }
    }

    // MARK: - registry.json

    @Test("registry.json 与目录同名同集；格子等于 SVG 的 viewBox，笔数等于 path 数；组、比例、出处合规则；Live Activity 用的记号登记了 widget")
    func registryMatchesCatalog() throws {
        let registry = try Self.decode(Registry.self, Self.registryPath)
        let names = registry.marks.map(\.name)
        let imagesets = try Self.imagesetNames()
        #expect(names == names.sorted() && Set(names).count == names.count, "registry 应按名字排序、不重名")
        #expect(names == imagesets, "registry 与 imageset 不一致；运行 python3 tools/notebook-icons/build.py")
        let grids: [String: [Int]] = ["icon": [32, 32], "figure": [36, 46]]
        for entry in registry.marks {
            let svg = try Self.svg(named: entry.name)
            #expect(svg.map { [$0.width, $0.height] } == entry.grid, "\(entry.name)：viewBox 与登记的格子 \(entry.grid) 不同")
            #expect(svg?.paths.count == entry.strokes, "\(entry.name)：path 数与登记的笔数 \(entry.strokes) 不同")
            #expect(["icon", "figure", "mark"].contains(entry.group), "\(entry.name)：组 \(entry.group)")
            if let grid = grids[entry.group] {
                #expect(entry.grid == grid, "\(entry.name)：\(entry.group) 的格子应是 \(grid)")
            }
            #expect(entry.scale == (entry.group == "icon" ? 0.8 : 1.0), "\(entry.name)：笔压比例 \(entry.scale)")
            #expect(["home", "onboarding", "night", "focus", "store", "notes"].contains(entry.origin), "\(entry.name)：出处 \(entry.origin)")
            #expect(!entry.targets.isEmpty && entry.targets.allSatisfy { ["app", "widget"].contains($0) }, "\(entry.name)：target \(entry.targets)")
            #expect(entry.strokes > 0)
        }
        let widget = Set(registry.marks.filter { $0.targets.contains("widget") }.map(\.name))
        #expect(widget == Self.widgetMarks, "登记了 widget 的记号：\(widget.sorted())")
    }
}
