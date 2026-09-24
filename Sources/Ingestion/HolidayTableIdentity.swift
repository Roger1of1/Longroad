import CryptoKit
import Foundation
import VitalsCore

/// 一次引擎运行用的假日表的身份（阶段 4 收口，裁定 R4-C-1）：区域 + 覆盖年份 + 表内容的摘要。
///
/// `EngineService` 每次运行后把它存进 `"_holidayTable"` 一行，下一次运行比对：不同（设置页改了居住地、设备地区变了、发版更新了
/// `Holidays.json`——例如补上 CN 2027 的调休）→ 全量重放（`EngineReplayReason.holidayTableChanged`），与换设备日期同口径。
///
/// 内容摘要只覆盖影响行的部分：`restDays` 与 `makeUpWorkdays`（排序后）；出处（`sources`）只是文献，不进摘要——改一条出处链接
/// 不值得整段重放。摘要 = SHA-256 over 固定域前缀 + 两个集合各自的个数与各日期串（UTF-8 字节数 + 字节，UInt32 小端），与
/// `FeatureRowDigest` 同一个理由不哈希 JSON：`Set` 的遍历顺序每个进程不同。
public struct HolidayTableIdentity: Sendable, Equatable, Codable {
    public let region: String
    public let coveredYears: [Int]
    /// 休息日与调休上班日的摘要（小写十六进制）。
    public let contentDigest: String

    /// 域前缀：字节布局改了就换版本号（旧身份随之全部对不上、全量重放一次）。
    static let domain = Data("DualVitals.HolidayTableIdentity.v1".utf8)

    public init(_ calendar: HolidayCalendar) {
        region = calendar.region
        coveredYears = calendar.coveredYears
        var hasher = SHA256()
        hasher.update(data: Self.domain)
        var buffer = Data()
        for set in [calendar.restDays, calendar.makeUpWorkdays] {
            Self.append(UInt32(set.count), to: &buffer)
            for key in set.sorted() {
                let bytes = Data(key.utf8)
                Self.append(UInt32(bytes.count), to: &buffer)
                buffer.append(bytes)
            }
        }
        hasher.update(data: buffer)
        contentDigest = hasher.finalize().map { byte in
            let hex = String(byte, radix: 16)
            return byte < 16 ? "0" + hex : hex
        }.joined()
    }

    private static func append(_ value: UInt32, to buffer: inout Data) {
        withUnsafeBytes(of: value.littleEndian) { buffer.append(contentsOf: $0) }
    }
}
