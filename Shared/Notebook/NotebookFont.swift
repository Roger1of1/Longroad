import CoreText
import SwiftUI
import Synchronization

/// Field Notebook 的字体与字号（D-UI-9）：正文 Alegreya Sans、标签 Alegreya Sans SC、读数 Reddit Mono、旁注 Reenie Beanie。
///
/// - 字体文件在 `Shared/Fonts/`（SIL OFL 1.1，许可全文 `OFL-*.txt` 随包），app 与 widget 的 Info.plist 都注册（`UIAppFonts`；
///   Live Activity 用同一套字，D-UI-10 第 1 条）. The two faces only the app draws (`Face.isAppOnly`: the italic, the pencil hand) are
///   in `App/Fonts/` and registered by the app alone (8 November 2026, UI review U12: about 418 KB less in the widget extension).
/// - **这是唯一一处 `Font.custom`**（源码守门 `DynamicTypeSourceGuardTests` 只放行本文件），一律 `Font.custom(_:size:relativeTo:)`：
///   字号取样稿的像素（390 点宽，像素即点），`relativeTo:` 让它跟随动态字体。The one other way a bundled face is taken is Home's
///   lining-figure roles (`LiningRole`, D-UI-14), through a CoreText descriptor at a size the caller scales with the same text style.
/// - 每个字面按 PostScript 名取（`Face`），不加 `.weight()`、`.bold()`、`.italic()`、`.monospacedDigit()`：那些会合成字形或悄悄换成别的字面；
///   Alegreya 的数字缺省就是比例旧式数字（D-UI-9 要的），Reddit Mono 缺省是等宽齐线、零不带斜杠。
/// - 名字拼错时 `Font.custom` 不报错、悄悄退回系统字体：`NotebookFontTests` 在云端从 TTF 的名字表读出 PostScript 名逐个核对；
///   DEBUG 构建第一次取字时再核对全部字面在本进程里确实注册了（`registrationChecked`，地图第 2.6 节），注册坏了 UI 测试当场崩。
/// - 中文没有对应字形，系统逐字回退到苹方；英文、数字与单位仍是这几种字（地图 Q5 的缺省，看过截图再定）。
///
/// 角色按样稿的类名归并（地图 map-assets-fonts.md 第 2.2 节的字号表）；每个角色的注释列出它覆盖的样稿类。新的字号先找现成的角色，
/// 反复出现的再在这里加一个。本文件同时编进 widget：只 import 两个 target 都有的系统框架（SwiftUI、CoreText、Synchronization），不 import 本仓库的包。
enum NotebookFont {

    /// 随包的字面：rawValue 是 TTF 名字表里的 PostScript 名（name ID 6），也是 `Shared/Fonts/` or `App/Fonts/` 里的文件名（去掉 `.ttf`）。
    enum Face: String, CaseIterable, Sendable {
        case text = "AlegreyaSans-Regular"
        case textItalic = "AlegreyaSans-Italic"
        case textMedium = "AlegreyaSans-Medium"
        /// 小型大写：字串照常写（"Slope"），字面把小写画成小型大写；VoiceOver 读原字串。
        case smallCaps = "AlegreyaSansSC-Medium"
        case monoLight = "RedditMono-Light"
        case mono = "RedditMono-Regular"
        /// 铅笔手写：只写不必读懂的旁注，从不承载必须读的信息（没有粗体）。
        case hand = "ReenieBeanie"
    }

    /// 取一个字面的某个字号，随 `style` 缩放。优先用下面的角色；只出现一次的特殊字号才直接用它。Under Bold Text (`boldText`) the
    /// face one bundled step heavier (`Face.bolder`).
    static func face(_ face: Face, size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        #if DEBUG
        _ = registrationChecked
        assertBundled(face)
        #endif
        return Font.custom(face.legible(bold: boldText).rawValue, size: size, relativeTo: style)
    }

    // MARK: - Bold Text

    /// Whether the roles read in this scope are for Bold Text (Settings › Accessibility › Display & Text Size, which SwiftUI reports
    /// as `legibilityWeight == .bold`). `Font.custom` takes a face by its PostScript name, and the system does not make a named
    /// face heavier for Bold Text, so the roles choose the heavier face themselves: a view reads its role inside
    /// `NotebookFont.role(for:_:)` with its environment's weight (`notebookText`, `notebookFont` and the button styles do), and
    /// every role read there comes one bundled face heavier, the sizes and text styles unchanged. Task-local, so a role read
    /// anywhere else is the regular face, and nothing outlives the read.
    @TaskLocal static var boldText: Bool = false

    /// `role` as it reads under `weight`: the roles it reads are one bundled face heavier for Bold Text (`boldText`).
    static func role(for weight: LegibilityWeight?, _ role: () -> Font) -> Font {
        $boldText.withValue(weight == .bold, operation: role)
    }

    /// The faces this process bundles and registers: every face in the app; in the widget extension all but the app-only ones
    /// (`Face.isAppOnly`). `LONGROAD_APP` is the app target's compilation condition (`project.yml`).
    static var bundledFaces: [Face] {
        #if LONGROAD_APP
        Face.allCases
        #else
        Face.allCases.filter { !$0.isAppOnly }
        #endif
    }

    #if DEBUG
    /// DEBUG：进程里第一次取字时核对 the faces it bundles (`bundledFaces`) 都已注册（app 与 widget 各核一次）。CoreText 按名字找不到字体时不报错、
    /// 给一个回退字体，所以比对取回的 PostScript 名。Info.plist 漏列或文件没进包时，UI 测试与预览在这里崩，而不是安静地出一屏系统字。
    /// 用 CoreText 而不是 `UIFont(name:size:)`：C 函数不属于任何 actor，这个静态量的初始化可以在任意线程上跑。
    private static let registrationChecked: Bool = {
        for face in bundledFaces {
            let font: CTFont = CTFontCreateWithName(face.rawValue as CFString, 12, nil)
            let found: String = CTFontCopyPostScriptName(font) as String
            assert(found == face.rawValue, "字体 \(face.rawValue) 没有注册（取到的是 \(found)）：查 Info.plist 的 UIAppFonts 与 Shared/Fonts/、App/Fonts/")
        }
        return true
    }()

    /// DEBUG: a face this process does not bundle (an app-only one in the widget extension) would fall back to the system font
    /// unseen; the previews and UI tests stop here instead.
    static func assertBundled(_ face: Face) {
        assert(bundledFaces.contains(face), "\(face.rawValue) is app-only (App/Fonts/): the widget extension does not bundle it")
    }
    #endif

    // MARK: - 标题（Alegreya Sans Medium）

    /// 28：引导页标题 `.otitle`。
    static var onboardingTitle: Font { face(.textMedium, size: 28, relativeTo: .title) }
    /// 27：详情页与设置页的标题 `.s-title`、`.p-title`。
    static var pageTitle: Font { face(.textMedium, size: 27, relativeTo: .title) }
    /// 24：锁定卡的标题 `.lc-b h2`。
    static var cardHeadline: Font { face(.textMedium, size: 24, relativeTo: .title) }
    /// 20：索引卡与方法页小节的标题 `.card h2`、`.msec h3`。
    static var sectionTitle: Font { face(.textMedium, size: 20, relativeTo: .title3) }
    /// 19：Live Activity 的那一句 `.la-say`。
    static var liveActivityLine: Font { face(.textMedium, size: 19, relativeTo: .title3) }
    /// 16.5：Live Activity 收尾的成本句 `.la-say.cost`（比进行中的那一句小一号，两行放得下）。
    static var liveActivityCost: Font { face(.textMedium, size: 16.5, relativeTo: .callout) }

    // MARK: - Home (D-UI-14, mock A2): upright Alegreya Sans with lining figures
    //
    // Home's public layer reads clearly in the app's own face: upright, no italics, no letter-spaced small caps (Roger, 26 October
    // 2026: what blurred the old Home was the italic sentence and the spaced small caps, not the face). Its digits are lining
    // figures ("A 25-min walk will do", "62% of today's road"), not Alegreya's old-style default; see `LiningRole`.

    /// 30 Medium: Home's verdict under the picture (`.today p`, the page's largest sentence).
    static var homeVerdict: LiningRole { LiningRole(.textMedium, size: 30, relativeTo: .title) }
    /// 18: Home's date in the header (`.date`).
    static var homeDate: LiningRole { LiningRole(.text, size: 18, relativeTo: .body) }
    /// 17: Home's summary line under the verdict (`.summary`).
    static var homeSummary: LiningRole { LiningRole(.text, size: 17, relativeTo: .body) }

    /// A role whose digits are lining figures (OpenType `lnum`, which Alegreya Sans carries) instead of the face's old-style
    /// default. `Font.custom` takes no font features and SwiftUI's `Font` has no figure-style modifier, so the face goes through a
    /// CoreText descriptor that carries the feature. Such a font has a fixed size: the caller scales `size` with
    /// `@ScaledMetric(relativeTo: relativeTo)` and asks for `font(scaledSize:)`, which then follows Dynamic Type as
    /// `Font.custom(_:size:relativeTo:)` does (`NotebookTextModifier` does this for every style with a `lining` role).
    struct LiningRole: Sendable {
        let face: Face
        /// The size at the default text size (points).
        let size: CGFloat
        /// The text style the size scales with.
        let relativeTo: Font.TextStyle

        init(_ face: Face, size: CGFloat, relativeTo: Font.TextStyle) {
            self.face = face
            self.size = size
            self.relativeTo = relativeTo
        }

        /// The role scaling with `relativeTo`, in the face's own figures: where no scaled size is at hand.
        var font: Font { NotebookFont.face(face, size: size, relativeTo: relativeTo) }

        /// The role at `scaledSize` points (already scaled for the text size) with lining figures. Made once per face and size
        /// (`made`): Home's verdict, date and summary read it on every frame of their text.
        func font(scaledSize: CGFloat) -> Font {
            #if DEBUG
            _ = NotebookFont.registrationChecked
            NotebookFont.assertBundled(face)
            #endif
            let key = Made.Key(face: face.legible(bold: NotebookFont.boldText), size: scaledSize)
            if let font = Self.made.withLock({ $0[key] }) { return font }
            let font: Font = Self.make(key)
            Self.made.withLock { fonts in
                // A handful of keys in practice (three roles, two faces, the text sizes in use); the bound only keeps a
                // pathological caller from growing it.
                if fonts.count >= Made.capacity { fonts.removeAll() }
                fonts[key] = font
            }
            return font
        }

        /// The fonts made so far (8 November 2026, UI review U13): CoreText built a descriptor and a font for each read before.
        private enum Made {
            struct Key: Hashable {
                let face: Face
                let size: CGFloat
            }

            static let capacity: Int = 64
        }

        private static let made = Mutex<[Made.Key: Font]>([:])

        private static func make(_ key: Made.Key) -> Font {
            let lining: [CFString: Any] = [kCTFontOpenTypeFeatureTag: "lnum", kCTFontOpenTypeFeatureValue: 1]
            let attributes: [CFString: Any] = [kCTFontNameAttribute: key.face.rawValue, kCTFontFeatureSettingsAttribute: [lining]]
            let descriptor: CTFontDescriptor = CTFontDescriptorCreateWithAttributes(attributes as CFDictionary)
            return Font(CTFontCreateWithFontDescriptor(descriptor, key.size, nil))
        }
    }

    // MARK: - 句子与正文（Alegreya Sans）

    /// 20 斜体：方法页题记 `.epi blockquote`。
    static var epigraph: Font { face(.textItalic, size: 20, relativeTo: .title3) }
    /// 18 斜体：条款与同意的那一句 `.agree p`。
    static var agreement: Font { face(.textItalic, size: 18, relativeTo: .title3) }
    /// 17.5 中等：读数条目的那一句、字段行 `.ttl`、`.drow b`、`.fv`。
    static var entrySentence: Font { face(.textMedium, size: 17.5, relativeTo: .body) }
    /// 17 中等：主按钮 `.primary`（「Start focus」）、`.di .x .xs`。
    static var button: Font { face(.textMedium, size: 17, relativeTo: .body) }
    /// 16 中等：次按钮与动作 `.secondary`、`.act`、`.alt`。
    static var secondaryButton: Font { face(.textMedium, size: 16, relativeTo: .callout) }
    /// 14 Medium: the Home Screen widget's Start focus and End focus button (Roger, 9 November 2026: the notebook's look, not the
    /// bold system caption it had). The app's primary button face at the size of that caption, following the same text style;
    /// Alegreya's smaller x-height makes 14 read as the caption's 12 did. A face the widget already bundles.
    static var widgetButton: Font { face(.textMedium, size: 14, relativeTo: .caption) }
    /// 16.5：导语与选项 `.lead`、`.k`、`.opt`、`.p-lead`、`.how li`。
    static var lead: Font { face(.text, size: 16.5, relativeTo: .callout) }
    /// 15 中等：药丸、来源行、开关与遮罩里的强调 `.pill`、`.src b`、`.toggle`、`.veilbox b`、`.checks b`、`.flag b`。
    static var emphasis: Font { face(.textMedium, size: 15, relativeTo: .subheadline) }
    /// 15.5：正文段落 `.sec p`、`.msec p`、`.cn`、`.lc-b p`、`.card p`。
    static var body: Font { face(.text, size: 15.5, relativeTo: .subheadline) }
    /// 14：读数条目的上下文与说明 `.ctx`、`.drow span`、`.msg`。
    static var context: Font { face(.text, size: 14, relativeTo: .footnote) }
    /// 14 中等：钢笔链接 `.link`、`.hide-again`、坡度档名 `.tier b`。
    static var link: Font { face(.textMedium, size: 14, relativeTo: .footnote) }
    /// 13.5：小字与页脚 `.fine`、`.foot`、`.note p`、`.agree p.small`。
    static var fine: Font { face(.text, size: 13.5, relativeTo: .footnote) }
    /// 13：图例与事实行的补充 `.legend`、`.facts dd>span`、`.src>div span`。
    static var legend: Font { face(.text, size: 13, relativeTo: .footnote) }
    /// 12.5：坡度档的说明、循环注 `.tier span`、`.loopnote`、`.end-foot small`。
    static var caption: Font { face(.text, size: 12.5, relativeTo: .caption) }

    // MARK: - 小型大写标签（Alegreya Sans SC Medium）
    //
    // One step larger than the mock since 23 October 2026 (Roger: the small-caps labels were too small and faint on a phone;
    // "labels one size larger and darker", Field Notebook style unchanged): header 15 → 16, entry 12.5 → 13.5, margin 11.5 → 12.5.
    // The Live Activity keeps the mock's 12.5 (`liveActivityLabel`): the system caps its height at 160 pt.

    /// 16（样稿 15）：页眉日期、返回按钮、小标题 `.date`、`.backbtn span`、`.sub-h`。
    static var headerLabel: Font { face(.smallCaps, size: 16, relativeTo: .subheadline) }
    /// 13.5：画下的题注 `.scene figcaption b`、`.other .dash`、`.epi figcaption`。
    static var captionLabel: Font { face(.smallCaps, size: 13.5, relativeTo: .footnote) }
    /// 13.5（样稿 12.5）：读数条目的标签与置信、小节标题 `.lab`、`.conf`、`.h3`、`.done`、`.reveal`、`.ce`、`.msec h4`。
    static var entryLabel: Font { face(.smallCaps, size: 13.5, relativeTo: .caption) }
    /// 12.5（样稿 11.5）：页边栏的标签与事实行的项名 `.mlab`、`.facts dt`、`.c-seg`。
    static var marginLabel: Font { face(.smallCaps, size: 12.5, relativeTo: .caption2) }
    /// 12.5: the Live Activity's label (lock screen and Dynamic Island, `.la-top`, `.xc`), the mock's entry-label size. It did not
    /// take the 23 October step up: the lock-screen view and the expanded island are capped at 160 pt by the system and already
    /// sit close to that cap with the two-line cost sentence and the rating figures.
    static var liveActivityLabel: Font { face(.smallCaps, size: 12.5, relativeTo: .caption) }

    // MARK: - 读数（Reddit Mono）：数据是印上去的、精确的；计时不出数字（A2），所以没有计时的角色。

    /// 54 细：详情页的大读数 `.big`。
    static var heroValue: Font { face(.monoLight, size: 54, relativeTo: .largeTitle) }
    /// 20 细：读数条目的数值 `.val`、`.lgv`。
    static var value: Font { face(.monoLight, size: 20, relativeTo: .title3) }
    /// 17 细：设置里的数值 `.num`。
    static var settingValue: Font { face(.monoLight, size: 17, relativeTo: .body) }
    /// 19：事实行的数值 `.facts dd b`。
    static var factValue: Font { face(.mono, size: 19, relativeTo: .title3) }
    /// 14：大读数的单位 `.big small`。
    static var heroUnit: Font { face(.mono, size: 14, relativeTo: .footnote) }
    /// 13：列表序号 `.how li::before`、`.xr-st span`、`.di .x .xw em`。
    static var listNumber: Font { face(.mono, size: 13, relativeTo: .footnote) }
    /// 12：事实行与小按钮 `.facts dd`、`.cap-btn`、`.la-top .wx em`、目录页码 `.toc .pg`。
    static var fact: Font { face(.mono, size: 12, relativeTo: .caption) }
    /// 11：数值的单位 `.val small`、`.num small`、`.lgv small`、`.formula span`。
    static var unit: Font { face(.mono, size: 11, relativeTo: .caption2) }
    /// 11 (the mock's 10.5 until 3 November 2026: Apple's 11-pt minimum for text): 时间戳与页码 `.stamp`、`.pgno`、`.h3n`.
    static var stamp: Font { face(.mono, size: 11, relativeTo: .caption2) }

    // MARK: - 铅笔旁注（Reenie Beanie）：每屏最多两处，从不承载必须读的信息。

    /// 22：页眉与画上的铅笔字 `.pencil`、`.scene .note`。
    static var pencilNote: Font { face(.hand, size: 22, relativeTo: .title2) }
    /// 19：图表与页面上的铅笔注 `.c-hand`、`.pnote`。
    static var chartNote: Font { face(.hand, size: 19, relativeTo: .title3) }
}

extension NotebookFont.Face {
    /// The face Bold Text draws instead (`NotebookFont.boldText`): one bundled step heavier, where the app bundles one. Alegreya
    /// Sans Regular becomes Medium and Reddit Mono Light becomes Regular; the faces with no heavier sibling in `Shared/Fonts/`
    /// (Alegreya Sans Medium, Italic and SC Medium, Reddit Mono Regular, Reenie Beanie) stay as they are rather than take a
    /// synthesized bold (`NotebookFont`'s rule: no `.bold()` or `.weight()`).
    var bolder: NotebookFont.Face {
        switch self {
        case .text: .textMedium
        case .monoLight: .mono
        case .textItalic, .textMedium, .smallCaps, .mono, .hand: self
        }
    }

    /// This face, or `bolder` for Bold Text.
    func legible(bold: Bool) -> NotebookFont.Face {
        bold ? bolder : self
    }

    /// Drawn by the app alone: the italic (Methods' epigraph, the agreement) and the pencil hand (margin and chart notes). Their
    /// files are in `App/Fonts/`, not `Shared/Fonts/`, and only the app's Info.plist registers them, so the widget extension does
    /// not carry them (8 November 2026, UI review U12: 418 KB). `NotebookFontTests` pins the folders, the two lists and that no
    /// widget code reads these roles.
    var isAppOnly: Bool {
        switch self {
        case .textItalic, .hand: true
        case .text, .textMedium, .smallCaps, .monoLight, .mono: false
        }
    }
}
