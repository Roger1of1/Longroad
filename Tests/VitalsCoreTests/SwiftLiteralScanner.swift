import Foundation

/// Swift 源码里的字符串字面量（阶段 6 `UIStringCatalogTests` 的源码守门用）：一个只认字面量、注释与括号的小词法器。
///
/// 认得：`//` 与嵌套的 `/* */` 注释（跳过）；`"…"`、`"""…"""`、`#"…"#` 字面量；`\(…)` 插值（里面照代码扫，嵌套的字面量各算一个）；
/// `#Preview` 之后到它的块结束（`inPreview`）；`.error(` / `.info(` 等 Logger 调用的第一个参数与嵌在它插值里的字面量（`inLogMessage`）。
/// 不认正则字面量（`/…/` 里的引号会被当成字符串开头）——app 与组件的源码里没有正则字面量，出现了这个测试会先报错而不是漏报。
struct SwiftLiteralScanner {

    struct Literal: Equatable {
        /// 两个引号之间的原文（转义与插值原样，如 `paywall.price \(offer.price)`）。
        let text: String
        /// 1 起的行号。
        let line: Int
        /// 开引号前的代码（跳过注释与字面量内容，去掉尾部空白）；判断「在哪个初始化器里」用它的结尾。
        let context: String
        let inPreview: Bool
        let inLogMessage: Bool
    }

    /// Logger 的级别方法：`logger.error("…")`、`Logger(…).notice("…")`。
    static let logMethods = ["trace", "debug", "info", "notice", "warning", "error", "fault", "critical", "log"]

    static func literals(in source: String) -> [Literal] {
        var scanner = SwiftLiteralScanner(source: source)
        scanner.run()
        return scanner.found
    }

    // MARK: - 私有

    private enum Frame {
        /// 代码；在插值里时记着括号深度与是否嵌在 Logger 消息里。
        case code(parenDepth: Int?, inLog: Bool)
        case string(StringFrame)
    }

    private struct StringFrame {
        let start: Int
        let line: Int
        let context: String
        let inPreview: Bool
        let isLog: Bool
        let multiline: Bool
        let hashes: Int
    }

    private let chars: [Character]
    private var index = 0
    private var line = 1
    private var stack: [Frame] = [.code(parenDepth: nil, inLog: false)]
    private var recentCode = ""
    private var braceDepth = 0
    private var previewDepths: [Int] = []
    private var pendingPreview = false
    private var found: [Literal] = []

    private init(source: String) {
        chars = Array(source)
    }

    private func peek(_ offset: Int = 0) -> Character? {
        let at = index + offset
        return at < chars.count ? chars[at] : nil
    }

    private func starts(with text: String) -> Bool {
        var offset = 0
        for character in text {
            guard peek(offset) == character else { return false }
            offset += 1
        }
        return true
    }

    private mutating func advance(_ count: Int = 1) {
        for _ in 0..<count where index < chars.count {
            if chars[index] == "\n" { line += 1 }
            index += 1
        }
    }

    private mutating func remember(_ character: Character) {
        recentCode.append(character)
        if recentCode.count > 160 { recentCode.removeFirst(recentCode.count - 120) }
    }

    private var inPreview: Bool { pendingPreview || !previewDepths.isEmpty }

    private mutating func run() {
        while index < chars.count, let top = stack.last {
            switch top {
            case .code(let parenDepth, let inLog):
                scanCode(parenDepth: parenDepth, inLog: inLog)
            case .string(let frame):
                scanString(frame)
            }
        }
    }

    private mutating func scanCode(parenDepth: Int?, inLog: Bool) {
        if starts(with: "//") {
            while let character = peek(), character != "\n" { advance() }
            return
        }
        if starts(with: "/*") {
            var depth = 0
            repeat {
                if starts(with: "/*") {
                    depth += 1
                    advance(2)
                } else if starts(with: "*/") {
                    depth -= 1
                    advance(2)
                } else {
                    advance()
                }
            } while depth > 0 && index < chars.count
            remember(" ")
            return
        }
        if starts(with: "#Preview") {
            pendingPreview = true
            for character in "#Preview" { remember(character) }
            advance(8)
            return
        }
        var hashes = 0
        while peek(hashes) == "#" { hashes += 1 }
        if peek(hashes) == "\"" {
            let multiline = peek(hashes + 1) == "\"" && peek(hashes + 2) == "\""
            let context = String(recentCode.reversed().drop { $0.isWhitespace }.reversed())
            let isLog = inLog || Self.isLogCall(context)
            advance(hashes + (multiline ? 3 : 1))
            stack.append(.string(StringFrame(
                start: index, line: line, context: context, inPreview: inPreview, isLog: isLog, multiline: multiline, hashes: hashes
            )))
            return
        }
        guard let character = peek() else { return }
        switch character {
        case "{":
            braceDepth += 1
            if pendingPreview {
                previewDepths.append(braceDepth)
                pendingPreview = false
            }
        case "}":
            if previewDepths.last == braceDepth { previewDepths.removeLast() }
            braceDepth -= 1
        case "(":
            if let parenDepth {
                stack[stack.count - 1] = .code(parenDepth: parenDepth + 1, inLog: inLog)
            }
        case ")":
            if let parenDepth {
                if parenDepth == 1 {
                    stack.removeLast()
                    advance()
                    return
                }
                stack[stack.count - 1] = .code(parenDepth: parenDepth - 1, inLog: inLog)
            }
        default:
            break
        }
        remember(character)
        advance()
    }

    private mutating func scanString(_ frame: StringFrame) {
        guard let character = peek() else { return }
        if character == "\\" {
            let marker = String(repeating: "#", count: frame.hashes)
            if starts(with: "\\" + marker + "(") {
                advance(1 + frame.hashes + 1)
                stack.append(.code(parenDepth: 1, inLog: frame.isLog))
            } else {
                advance(2)
            }
            return
        }
        let closing = (frame.multiline ? "\"\"\"" : "\"") + String(repeating: "#", count: frame.hashes)
        if starts(with: closing) {
            found.append(Literal(
                text: String(chars[frame.start..<index]), line: frame.line, context: frame.context,
                inPreview: frame.inPreview, inLogMessage: frame.isLog
            ))
            stack.removeLast()
            advance(closing.count)
            for placeholder in "\"_\"" { remember(placeholder) }
            return
        }
        advance()
    }

    /// 开引号前的代码以 `.error(` 之类结尾（Logger 的级别方法，第一个参数）。
    private static func isLogCall(_ context: String) -> Bool {
        logMethods.contains { context.hasSuffix("." + $0 + "(") }
    }
}
