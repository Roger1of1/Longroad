import Foundation
import Testing
@testable import VitalsCore

/// `CanonicalJSON`：场景快照与会话两列的规范编码（`.sortedKeys` + 日期 `.secondsSince1970`）。已落库字节不许变。
@Suite("规范 JSON 编码")
struct CanonicalJSONTests {

    /// 键的声明顺序故意不是字母序（不排序时的输出与排序后不同），带日期、可选值与嵌套字典；字符串里带 `/`：
    /// Foundation 默认把它转义成 `\/`，编码器选项若多了 `.withoutEscapingSlashes`，只有样本里有 `/` 才比得出来。
    private struct Sample: Codable, Equatable {
        var zeta: Double
        var alpha: Date
        var middle: [Int]
        var beta: String?
        var nested: [String: Double]
    }

    private static let sample = Sample(
        zeta: 0.1 + 0.2, alpha: Date(timeIntervalSince1970: 1_772_294_400.25), middle: [3, 1, 2],
        beta: "读书 / 走动", nested: ["y": 1.5, "b": -2, "k": 0.125]
    )

    /// 改前 `SceneSnapshotCodec` / `FocusSessionCodec` 的编码器配置，原样抄一份。
    private static func legacyEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }

    /// 改前两个 codec 的解码器配置。
    private static func legacyDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }

    @Test("编码与改前两个 codec 的配置逐字节相同，解码互通")
    func matchesLegacyConfiguration() throws {
        let data = try CanonicalJSON.encode(Self.sample)
        #expect(data == (try Self.legacyEncoder().encode(Self.sample)))
        #expect(try CanonicalJSON.decode(Sample.self, from: data) == Self.sample)
        #expect(try Self.legacyDecoder().decode(Sample.self, from: data) == Self.sample)
        #expect(try CanonicalJSON.decode(Sample.self, from: try Self.legacyEncoder().encode(Self.sample)) == Self.sample)
    }

    @Test("键按字母序（嵌套字典也排）、日期是 1970 纪元秒（不是 Foundation 默认的 2001 纪元）")
    func sortedKeysAndUnixSeconds() throws {
        let text = String(decoding: try CanonicalJSON.encode(Self.sample), as: UTF8.self)
        #expect(text.hasPrefix(#"{"alpha":1772294400.25,"beta":"#), "\(text)")
        #expect(text.contains(#""nested":{"b":-2,"k":0.125,"y":1.5}"#), "\(text)")
        #expect(text.contains(#""beta":"读书 \/ 走动""#), "斜杠照 Foundation 默认转义（已落库的字节就是这样）：\(text)")
        #expect(text.hasSuffix(#""zeta":0.30000000000000004}"#), "\(text)")
    }
}
