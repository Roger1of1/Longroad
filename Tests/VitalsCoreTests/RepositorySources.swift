import Foundation

/// 仓库里的 Swift 源码（按 `#filePath` 找仓库根，阶段 5 `XcodeCatalogTests` 的先例）：相对路径 → 内容。
enum RepositorySources {

    /// 仓库根目录（本文件在 Tests/VitalsCoreTests/ 下）。
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// `folders` 下的全部 `.swift` 文件（相对仓库根的路径，按路径排序）。
    static func swiftFiles(in folders: [String]) throws -> [(path: String, source: String)] {
        var files: [(path: String, source: String)] = []
        for folder in folders {
            let base = root.appendingPathComponent(folder)
            let enumerator = FileManager.default.enumerator(at: base, includingPropertiesForKeys: nil)
            while let url = enumerator?.nextObject() as? URL {
                guard url.pathExtension == "swift" else { continue }
                let relative = folder + String(url.standardizedFileURL.path.dropFirst(base.standardizedFileURL.path.count))
                files.append((relative, try String(contentsOf: url, encoding: .utf8)))
            }
        }
        return files.sorted { $0.path < $1.path }
    }

    /// `tools/ui-strings-legacy.txt`：尚未重建、仍含中文字面量的旧文件（棘轮；`#` 开头的行与空行是注释）。
    static func legacyPaths() throws -> [String] {
        let text = try String(contentsOf: root.appendingPathComponent("tools/ui-strings-legacy.txt"), encoding: .utf8)
        return text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }
}
