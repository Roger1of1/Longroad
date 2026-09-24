import Foundation
import VitalsCore

/// 实验包落库与进事件日志的唯一编码约定（阶段 4 计划 Global Constraints：事件 detail 一律 `.sortedKeys` + 日期 `.secondsSince1970`）。
///
/// `VitalsCore.CanonicalJSON` 的薄包装：同一值两次编码逐字节相同，Storage 的 `ExperimentUnitRecord.payload`（Task 8）、
/// `experimentAnalysis` 事件（Task 9、10）都只经这里，不各自 `JSONEncoder()`。
public enum ExperimentCodec {
    public static func encodeUnit(_ unit: ExperimentUnit) throws -> Data {
        try CanonicalJSON.encode(unit)
    }

    public static func decodeUnit(_ data: Data) throws -> ExperimentUnit {
        try CanonicalJSON.decode(ExperimentUnit.self, from: data)
    }

    /// 本包其它可落库类型（分析结果、生命周期状态等）的同口径编码。
    public static func encode<Value: Encodable>(_ value: Value) throws -> Data {
        try CanonicalJSON.encode(value)
    }

    public static func decode<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
        try CanonicalJSON.decode(type, from: data)
    }
}
