import Foundation
import Testing

/// 确定性守门（计划 Global Constraints「确定性」、依赖边界）：扫 `Sources/Insights` 的源码（去掉注释），不许读时钟、系统日历与时区、
/// 系统随机源与 `Hasher`、开 `Task`，不许 import SwiftData / HealthKit / os / SwiftUI / 不在依赖边界里的包。
@Suite("Insights 源码守门：确定性与依赖边界")
struct InsightsSourceGuardTests {

    /// 仓库根（本文件在 Tests/InsightsTests/ 下）。
    private static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    private static func sources() throws -> [(name: String, code: String)] {
        let folder = root.appendingPathComponent("Sources/Insights")
        // 包按功能分了子目录：递归找，名字是相对包根的路径。
        let names = (FileManager.default.subpaths(atPath: folder.path) ?? []).filter { $0.hasSuffix(".swift") }.sorted()
        return try names.map { name in
            let text = try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
            // 去掉注释：整行 `//` 与行尾 `//`（本包没有含 `//` 的字符串字面量）。
            let code = text.split(separator: "\n", omittingEmptySubsequences: false).map { line -> Substring in
                guard let range = line.range(of: "//") else { return line }
                return line[..<range.lowerBound]
            }.joined(separator: "\n")
            return (name, code)
        }
    }

    @Test("包内不引用 Date()、Calendar.current、TimeZone.current（源码扫描，沿用阶段 4 的守门写法）；也不用随机源、Hasher、Task，不越依赖边界")
    func noClockCalendarOrRandomness() throws {
        let files = try Self.sources()
        #expect(files.count > 50)
        let forbidden = [
            "Date()", "Date.now", "Calendar.current", "Calendar.autoupdatingCurrent", "TimeZone.current", "TimeZone.autoupdatingCurrent",
            "Locale.current", ".random(", "SystemRandomNumberGenerator", "Hasher(", "Task {", "Task(", "Task.detached", "DispatchQueue",
            "print(",
        ]
        let allowedImports: Set<String> = ["Foundation", "VitalsCore", "ModelEngine", "AgeEngine"]
        for (name, code) in files {
            for token in forbidden {
                #expect(!code.contains(token), "\(name) 用了 \(token)")
            }
            for line in code.split(separator: "\n") where line.trimmingCharacters(in: .whitespaces).hasPrefix("import ") {
                let module = line.trimmingCharacters(in: .whitespaces).dropFirst("import ".count).trimmingCharacters(in: .whitespaces)
                #expect(allowedImports.contains(module), "\(name) import \(module)")
            }
        }
    }

    @Test("一个文件一个类型：每个文件至多声明一个顶层类型（扩展文件只扩展已有类型）")
    func oneTypePerFile() throws {
        for (name, code) in try Self.sources() {
            let declarations = code.split(separator: "\n").filter { line in
                ["public enum ", "public struct ", "public final class ", "public protocol ", "enum ", "struct "].contains { line.hasPrefix($0) }
            }
            #expect(declarations.count <= 1, "\(name)：\(declarations)")
        }
    }
}
