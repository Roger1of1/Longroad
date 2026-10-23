import Foundation
import Testing

/// 不接第三方 SDK（owner 2026-10-08）：没有统计、崩溃收集、广告或任何外部包——隐私标签因此能一直是「不收集数据」，这本身是卖点。
/// 崩溃与耗电只用系统自带的：TestFlight / App Store 版进 Xcode Organizer，MetricKit 载荷只存在本机、由本人在诊断报告里自己决定发不发。
///
/// 这里守四件事（加依赖要先改这里并写明理由，等于先过 owner 这一关）：Swift 包没有外部依赖；Xcode 工程只依赖本仓库的包；仓库里没有
/// 预编译的二进制框架；app 与组件的隐私清单都是不追踪、不收集。
///
/// 仓库里唯一的第三方素材是 Field Notebook 的四种随包字体（SIL OFL 1.1，D-UI-9 由 owner 2026-10-09 批准）：是数据不是代码，
/// 许可全文随包，来源、PostScript 名与注册由 `NotebookFontTests` 守。
///
/// Exception (widget-animation spike, 23 October 2026): `examples/widget-animation-mvp/` is a standalone example that is not in
/// Package.swift or project.yml and is never linked into the app or widget. It contains font-building code and a timer/font-masking
/// technique adapted from the MIT-licensed WidgetAnimation and Custom-Widgets projects, with the notices in its Licenses/ folder.
/// `noBinaryFrameworks()` scans `examples` too, so precompiled binaries are refused there as well.
@Suite("源码：不接第三方 SDK，隐私清单保持「不收集」")
struct ThirdPartyDependencyGuardTests {

    /// 去掉 `//` 注释行（说明文字里可以提到这些写法）。
    static func codeLines(_ path: String) throws -> [String] {
        let text = try String(contentsOf: RepositorySources.root.appendingPathComponent(path), encoding: .utf8)
        return text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") && !$0.trimmingCharacters(in: .whitespaces).hasPrefix("#") }
    }

    @Test("Package.swift 没有任何外部包（`.package(`）")
    func packageHasNoExternalDependencies() throws {
        let lines = try Self.codeLines("Package.swift")
        #expect(!lines.isEmpty)
        let external = lines.filter { $0.contains(".package(") }
        #expect(external.isEmpty, "Swift 包加了外部依赖：\(external)")
    }

    @Test("project.yml 只依赖本仓库的包：packages 只有 LongroadKit（本地路径），target 的依赖只有本仓库的 target 与 LongroadKit 的产品")
    func projectDependsOnlyOnThisRepository() throws {
        let lines = try Self.codeLines("project.yml")
        #expect(!lines.isEmpty)

        // 顶层 `packages:` 一节：到下一个顶层键为止。
        guard let start = lines.firstIndex(where: { $0.hasPrefix("packages:") }) else {
            Issue.record("project.yml 没有 packages 一节")
            return
        }
        let block = lines[(start + 1)...].prefix { $0.isEmpty || $0.hasPrefix(" ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        #expect(block == ["LongroadKit:", "path: ."], "packages 一节应只有本地的 LongroadKit：\(block)")

        let dependencies = lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.hasPrefix("- ") && $0.contains(":") }
        for kind in ["framework:", "carthage:", "bundle:"] {
            let found = dependencies.filter { $0.hasPrefix("- " + kind) }
            #expect(found.isEmpty, "工程里出现了预编译或外部依赖（\(kind)）：\(found)")
        }
        let packages = dependencies.filter { $0.hasPrefix("- package:") }
        #expect(!packages.isEmpty)
        for entry in packages {
            let name = entry.dropFirst("- package:".count).trimmingCharacters(in: .whitespaces)
            #expect(name == "LongroadKit" || name.hasPrefix("LongroadKit/"), "依赖了本仓库以外的包：\(entry)")
        }
    }

    @Test("仓库里没有预编译的二进制框架（.xcframework、.framework、静态库 .a）")
    func noBinaryFrameworks() throws {
        var found: [String] = []
        for folder in ["App", "Widget", "Shared", "Sources", "Tests", "UITests", "tools", "examples"] {
            let base = RepositorySources.root.appendingPathComponent(folder)
            let enumerator = FileManager.default.enumerator(at: base, includingPropertiesForKeys: nil)
            while let url = enumerator?.nextObject() as? URL {
                if ["xcframework", "framework", "a"].contains(url.pathExtension) {
                    found.append(folder + String(url.standardizedFileURL.path.dropFirst(base.standardizedFileURL.path.count)))
                }
            }
        }
        #expect(found.isEmpty, "仓库里有预编译的二进制：\(found)")
    }

    @Test("App 与组件的隐私清单：不追踪、没有追踪域名、不收集任何数据类型")
    func privacyManifestsCollectNothing() throws {
        for path in ["App/PrivacyInfo.xcprivacy", "Widget/PrivacyInfo.xcprivacy"] {
            let data = try Data(contentsOf: RepositorySources.root.appendingPathComponent(path))
            let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
            let manifest = try #require(plist, "\(path) 解不开")
            #expect(manifest["NSPrivacyTracking"] as? Bool == false, "\(path)：NSPrivacyTracking 应为 false")
            #expect((manifest["NSPrivacyTrackingDomains"] as? [Any])?.isEmpty == true, "\(path)：不应有追踪域名")
            #expect((manifest["NSPrivacyCollectedDataTypes"] as? [Any])?.isEmpty == true, "\(path)：不应声明收集的数据类型")
        }
    }
}
