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
///
/// **规则日历**（阶段 5 C 线，裁定 R-P5-C1，修订 R4-C-1）：US 改为按规则生成（`HolidayRule`），覆盖所有年份，逐年身份没有意义——
/// 身份记规则的标识 `rule`（`"<kind>.v<version>"`），摘要在两个集合之后追加 `UInt32(1)` + 标识的 UTF-8 字节数与字节；`coveredYears`
/// 为空。静态表的 `rule` 为 nil：JSON 里不写这个键、摘要不追加任何字节，身份与加规则之前**逐字节相同**（CN / GB / JP 的用户不重放）。
/// 于是：旧版 US 静态表的库升级后恰好全量重放一次（身份不同）；规则升版本再恰好一次；平时新的一年到来不改身份、不重放。
public struct HolidayTableIdentity: Sendable, Equatable, Codable {
    public let region: String
    public let coveredYears: [Int]
    /// 休息日与调休上班日（与规则标识）的摘要（小写十六进制）。
    public let contentDigest: String
    /// 规则日历的标识（`HolidayRule.identifier`）；静态表 nil（编码时不写键）。
    public let rule: String?

    /// 域前缀：字节布局改了就换版本号（旧身份随之全部对不上、全量重放一次）。
    /// 改名 Longroad（裁定 R-P6-33，上架前）：前缀里的产品名随之换，字节布局不变、版本号不变；钉住的摘要（`EngineServiceHolidayReplayTests`、
    /// `USHolidayRuleTests`）按新前缀用 Python hashlib 重算。改名前写下的身份行与新身份不等、全量重放一次——新 bundle id 下旧行只可能
    /// 经备份导入进来，而导入本来就整段重放（`ImportReplay`）。
    static let domain = Data("Longroad.HolidayTableIdentity.v1".utf8)

    public init(_ calendar: HolidayCalendar) {
        region = calendar.region
        coveredYears = calendar.coveredYears
        rule = calendar.rule?.identifier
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
        if let rule {
            let bytes = Data(rule.utf8)
            Self.append(UInt32(1), to: &buffer)
            Self.append(UInt32(bytes.count), to: &buffer)
            buffer.append(bytes)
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
