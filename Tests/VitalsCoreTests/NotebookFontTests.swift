import Foundation
import Testing

/// Field Notebook 的随包字体（D-UI-9；计划 2026-10-10 第 5 节第 1a 步）。`Font.custom` 名字拼错不报错、悄悄退回系统字体，
/// 所以这里在云端把三件事钉住：`Shared/Fonts/` 里的 TTF 是钉住的上游静态文件（未子集化、未实例化——Reenie Beanie 的名字表声明了
/// 保留字体名，OFL 第 3 条不许改过的版本用它）；`Shared/Notebook/NotebookFont.swift` 的 `Face` 用的 PostScript 名与 TTF 名字表
/// （name ID 6）逐个相同；两个 target 的 Info.plist 都注册了全部字体、每个字族的 OFL 许可全文随包（OFL 第 2 条），文件名互不相同
///（资源平铺在包根，两个 `OFL.txt` 会让构建报「Multiple commands produce」）。
///
/// 字体是 owner 2026-10-09 批准 D-UI-9 时一并定下的（「不接任何第三方依赖」管的是代码；字体是数据，许可随包）。来源：
///
/// | 文件 | sha256 | 地址 |
/// |---|---|---|
/// | AlegreyaSans-Regular.ttf | 8fab634196007afca839f1e5a6fb300976daff55d8528b590ef032f01b14ea10 | raw.githubusercontent.com/google/fonts/main/ofl/alegreyasans/ |
/// | AlegreyaSans-Italic.ttf | f49f6f2bdd84df850b25b0f8185d8a051e1d1eb2dd08e2f91b8c7b86d9a9e1a6 | 同上 |
/// | AlegreyaSans-Medium.ttf | 4b89fe7804fd1485ec2757795a53ffdb66e1206dd56f844c2d72b3c944815b43 | 同上 |
/// | AlegreyaSansSC-Medium.ttf | 532c7dc4bc0fe8109d2c5f17829d9985597aacb86e8001023e045d4ee00f356a | …/ofl/alegreyasanssc/ |
/// | RedditMono-Light.ttf | b8dcf3fd8bd195d6ae38c9bd6c105dacea2c962cf3bddb78ecb22a388ec62895 | raw.githubusercontent.com/reddit/redditsans/60e19b50bde6de34b695591a8a047a6a3618a37c/fonts/mono/ttf/ |
/// | RedditMono-Regular.ttf | ff6ef6032cd6fd7ba2959d44379280e5670914530dd782c5231aba9520b90499 | 同上（Google Fonts METADATA 钉的提交；Google 只发可变字体，其命名实例没有 PostScript 名） |
/// | ReenieBeanie.ttf | 0ea608aa325bf9e11c9590cc0b63dcf7cd215e270784f1ebbe6fad4927b31ff8 | …/ofl/reeniebeanie/ |
///
/// 许可：`OFL-AlegreyaSans.txt`、`OFL-AlegreyaSansSC.txt`、`OFL-ReenieBeanie.txt` 是 google/fonts 各字族目录的 `OFL.txt`，
/// `OFL-RedditMono.txt` 是 redditsans 同一提交的 `OFL.txt`（与 google/fonts 的 redditmono 那份逐字节相同）；都原样随包、不改一字。
///
/// Two folders since 8 November 2026 (UI review U12): `Shared/Fonts/` goes into both targets, `App/Fonts/` into the app alone (the
/// italic and the pencil hand, `NotebookFont.Face.isAppOnly`, which no widget view draws: 418 KB the extension no longer carries).
///
/// The fonts the drawn widget moves in (`LRFilm*` and `LRGround*`, Widget/DrawnFigure/), whose glyphs are pictures and no letters, stand after these in both
/// Info.plists; `BuildVariantGuardTests` holds them to their folder.
@Suite("资产：Field Notebook 随包字体（PostScript 名、注册、许可）")
struct NotebookFontTests {

    /// Both targets' fonts (`Shared/` goes into the app and the widget extension).
    static let fontsFolder = "Shared/Fonts"
    /// The app's alone (`App/` goes into the app only).
    static let appFontsFolder = "App/Fonts"
    static let fontSource = "Shared/Notebook/NotebookFont.swift"
    static let appPlist = "App/Info.plist"
    static let widgetPlist = "Widget/Info.plist"
    static let licenseSentence = "SIL Open Font License, Version 1.1"
    /// The PostScript names of the app-only faces (`NotebookFont.Face.isAppOnly`).
    static let appOnlyFaces: Set<String> = ["AlegreyaSans-Italic", "ReenieBeanie"]

    /// 钉住的上游文件：文件名 → （字节数，name ID 5 的版本号开头）。换版本要同时改这里与上面的来源表。
    static let pinned: [String: (bytes: Int, version: String)] = [
        "AlegreyaSans-Regular.ttf": (263_804, "Version 2.004"),
        "AlegreyaSans-Italic.ttf": (271_096, "Version 2.004"),
        "AlegreyaSans-Medium.ttf": (264_612, "Version 2.004"),
        "AlegreyaSansSC-Medium.ttf": (266_120, "Version 2.003"),
        "RedditMono-Light.ttf": (149_816, "Version 1.014"),
        "RedditMono-Regular.ttf": (149_236, "Version 1.014"),
        "ReenieBeanie.ttf": (147_036, "Version 1.000"),
    ]

    /// 读 TrueType 的表目录、名字表与 OS/2（只读这里用得到的几项）。
    struct TrueTypeFont {
        let bytes: [UInt8]

        func u16(_ offset: Int) -> Int {
            Int(bytes[offset]) << 8 | Int(bytes[offset + 1])
        }

        func u32(_ offset: Int) -> Int {
            u16(offset) << 16 | u16(offset + 2)
        }

        /// 表的偏移（没有这张表就是 nil）。
        func table(_ tag: String) -> Int? {
            for index in 0..<u16(4) {
                let record = 12 + 16 * index
                if String(decoding: bytes[record..<(record + 4)], as: UTF8.self) == tag {
                    return u32(record + 8)
                }
            }
            return nil
        }

        /// 名字表的某一项：先取 Windows（平台 3、编码 1、语言 0x409）的 UTF-16BE，没有再取 Mac（平台 1、编码 0）的那一条。
        func name(_ id: Int) -> String? {
            guard let table = table("name") else { return nil }
            let count = u16(table + 2)
            let storage = table + u16(table + 4)
            var mac: String?
            for index in 0..<count {
                let record = table + 6 + 12 * index
                guard u16(record + 6) == id else { continue }
                let platform = u16(record), encoding = u16(record + 2), language = u16(record + 4)
                let start = storage + u16(record + 10)
                let raw = Array(bytes[start..<(start + u16(record + 8))])
                if platform == 3, encoding == 1, language == 0x409 {
                    let units = stride(from: 0, to: raw.count - 1, by: 2).map { UInt16(raw[$0]) << 8 | UInt16(raw[$0 + 1]) }
                    return String(decoding: units, as: UTF16.self)
                }
                if platform == 1, encoding == 0, mac == nil {
                    mac = String(decoding: raw, as: UTF8.self)
                }
            }
            return mac
        }

        /// OS/2 的 fsType（嵌入许可位；0 = 可安装）。
        var fsType: Int? {
            table("OS/2").map { u16($0 + 8) }
        }

        /// 字族名：name ID 16（排版字族）优先，没有就用 name ID 1。
        var family: String? {
            name(16) ?? name(1)
        }
    }

    static func url(_ path: String) -> URL {
        RepositorySources.root.appendingPathComponent(path)
    }

    /// A font folder's files（隐藏文件除外：Mac 的 Finder 会留下 `.DS_Store`，它被 .gitignore 挡在仓库外）。
    static func folderEntries(_ folder: String = fontsFolder) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: url(folder).path).filter { !$0.hasPrefix(".") }.sorted()
    }

    static func fontFiles(_ folder: String = fontsFolder) throws -> [String] {
        try folderEntries(folder).filter { $0.hasSuffix(".ttf") }
    }

    /// Every bundled font file, the app's alone included.
    static func allFontFiles() throws -> [String] {
        try (fontFiles() + fontFiles(appFontsFolder)).sorted()
    }

    /// The folder a font file is in.
    static func folder(of file: String) throws -> String {
        try fontFiles(appFontsFolder).contains(file) ? appFontsFolder : fontsFolder
    }

    static func font(_ file: String) throws -> TrueTypeFont {
        TrueTypeFont(bytes: [UInt8](try Data(contentsOf: url("\(try folder(of: file))/\(file)"))))
    }

    /// A target's `UIAppFonts`.
    static func registeredFonts(_ plist: String) throws -> [String] {
        let data = try Data(contentsOf: url(plist))
        let dictionary = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        return dictionary["UIAppFonts"] as? [String] ?? []
    }

    /// `NotebookFont.Face` 的 rawValue（PostScript 名）。
    static func faceNames() throws -> [String] {
        let source = try String(contentsOf: url(fontSource), encoding: .utf8)
        let lines = source.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let start = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("enum Face:") }) else { return [] }
        var names: [String] = []
        for line in lines[(start + 1)...] {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed == "}" { break }
            guard trimmed.hasPrefix("case "), let quote = trimmed.firstIndex(of: "\"") else { continue }
            names.append(String(trimmed[trimmed.index(after: quote)...].prefix { $0 != "\"" }))
        }
        return names
    }

    @Test("Shared/Fonts and App/Fonts 只有钉住的上游 TTF 与 OFL-*.txt：字节数与版本号对得上、可安装嵌入、文件名就是 PostScript 名; App/Fonts holds the app-only faces")
    func bundledFontsArePinnedUpstreamFiles() throws {
        for folder in [Self.fontsFolder, Self.appFontsFolder] {
            let stray = try Self.folderEntries(folder).filter { !$0.hasSuffix(".ttf") && !($0.hasPrefix("OFL-") && $0.hasSuffix(".txt")) }
            #expect(stray.isEmpty, "\(folder)：\(stray)")
        }
        #expect(Set(try Self.fontFiles(Self.appFontsFolder)) == Set(Self.appOnlyFaces.map { $0 + ".ttf" }), "App/Fonts: the app-only faces")
        let files = try Self.allFontFiles()
        #expect(Set(files).count == files.count, "a font in both folders: \(files)")
        #expect(Set(files) == Set(Self.pinned.keys), "字体文件：\(files)")
        for file in files {
            let font = try Self.font(file)
            #expect(font.bytes.count == Self.pinned[file]?.bytes, "\(file)：字节数 \(font.bytes.count)，不是钉住的上游文件（子集化或实例化过？）")
            let version = font.name(5) ?? ""
            #expect(version.hasPrefix(Self.pinned[file]?.version ?? "-"), "\(file)：版本 \(version)")
            #expect(font.fsType.map { $0 & 0x000E == 0 } == true, "\(file)：fsType \(String(describing: font.fsType))，嵌入受限")
            #expect(font.name(6).map { $0 + ".ttf" } == file, "\(file)：PostScript 名 \(font.name(6) ?? "nil") 与文件名不一致")
        }
    }

    @Test("NotebookFont.Face 的 PostScript 名与 TTF 名字表逐个相同（拼错了 Font.custom 会悄悄退回系统字体）")
    func faceNamesMatchTheFonts() throws {
        let faces = try Self.faceNames()
        #expect(!faces.isEmpty, "\(Self.fontSource) 里没解析出 Face")
        #expect(Set(faces).count == faces.count, "Face 重名：\(faces)")
        let postScriptNames = try Self.allFontFiles().compactMap { try Self.font($0).name(6) }
        #expect(Set(faces) == Set(postScriptNames), "Face：\(faces.sorted())；TTF：\(postScriptNames.sorted())")
    }

    @Test("The app's Info.plist lists every font, the widget's those of Shared/Fonts（文件名，资源平铺在包根）")
    func eachTargetRegistersItsFonts() throws {
        let expected: [String: [String]] = [
            Self.appPlist: try Self.allFontFiles(),
            Self.widgetPlist: try Self.fontFiles(),
        ]
        for (plist, files) in expected {
            #expect(!files.isEmpty)
            let registered = try Self.registeredFonts(plist)
            #expect(registered.count == Set(registered).count, "\(plist)：UIAppFonts 有重复")
            let letters: [String] = registered.filter { !BuildVariantGuardTests.isDrawnFont($0) }
            #expect(Set(letters) == Set(files), "\(plist)：UIAppFonts \(letters.sorted())，expected \(files.sorted())")
        }
    }

    @Test("NotebookFont.Face.isAppOnly names the faces in App/Fonts, and no widget or shared code reads an app-only role")
    func appOnlyFacesStayInTheApp() throws {
        let source = try String(contentsOf: Self.url(Self.fontSource), encoding: .utf8)
        #expect(source.contains("case .textItalic, .hand: true"), "isAppOnly: the italic and the hand")
        let appOnlyRoles = [
            "NotebookFont.epigraph", "NotebookFont.agreement", "NotebookFont.pencilNote", "NotebookFont.chartNote",
            ".notebookText(.pencilNote", ".notebookText(.chartNote", ".notebookFont(.pencilNote", ".notebookFont(.chartNote",
            "(.textItalic,", "(.hand,",
        ]
        let definitions: Set<String> = [Self.fontSource, "Shared/Notebook/NotebookTextStyle.swift"]
        for file in try RepositorySources.swiftFiles(in: ["Shared", "Widget"]) where !definitions.contains(file.path) {
            for role in appOnlyRoles {
                #expect(!file.source.contains(role), "\(file.path) reads \(role), whose face the widget extension does not bundle")
            }
        }
    }

    @Test("每个字族的 OFL 许可全文随包、文件名互不相同；没有多余的许可，App / Shared / Widget 里没有叫 OFL.txt 的文件")
    func everyFamilyShipsItsLicense() throws {
        let families = Set(try Self.allFontFiles().compactMap { try Self.font($0).family })
        #expect(families == ["Alegreya Sans", "Alegreya Sans SC", "Reddit Mono", "Reenie Beanie"], "字族：\(families.sorted())")
        func license(_ family: String) -> String { "OFL-" + family.replacingOccurrences(of: " ", with: "") + ".txt" }
        // Each target carries the licence of every family it bundles: the widget the licences in Shared/Fonts, the app those
        // and the ones in App/Fonts, none twice.
        let sharedFamilies = Set(try Self.fontFiles().compactMap { try Self.font($0).family })
        let sharedLicenses = Set(try Self.folderEntries().filter { $0.hasPrefix("OFL-") })
        let appLicenses = Set(try Self.folderEntries(Self.appFontsFolder).filter { $0.hasPrefix("OFL-") })
        #expect(sharedLicenses == Set(sharedFamilies.map(license)), "Shared/Fonts 的许可文件：\(sharedLicenses.sorted())")
        #expect(sharedLicenses.isDisjoint(with: appLicenses), "a licence in both folders")
        #expect(sharedLicenses.union(appLicenses) == Set(families.map(license)), "许可文件：\(appLicenses.sorted())")
        let licenses: [(folder: String, file: String)] = sharedLicenses.map { (Self.fontsFolder, $0) }
            + appLicenses.map { (Self.appFontsFolder, $0) }
        for (folder, license) in licenses {
            let text = try String(contentsOf: Self.url("\(folder)/\(license)"), encoding: .utf8)
            #expect(text.contains(Self.licenseSentence), "\(license) 不是 OFL 1.1 全文")
            #expect(text.count > 4_000, "\(license) 只有 \(text.count) 字，不是全文")
        }
        for folder in ["App", "Shared", "Widget"] {
            let enumerator = FileManager.default.enumerator(at: Self.url(folder), includingPropertiesForKeys: nil)
            while let file = enumerator?.nextObject() as? URL {
                #expect(file.lastPathComponent != "OFL.txt", "\(folder)：\(file.path) 会与别的许可在包根撞名")
            }
        }
    }
}
