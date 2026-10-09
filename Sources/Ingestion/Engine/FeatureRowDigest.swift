import CryptoKit
import Foundation
import ModelEngine

/// 引擎输入行的**前缀摘要**：检查点靠它自证「算我的那些行与现在库里的行逐字段相同」（审查第三步 S1 第 1 条）。
///
/// `EngineRunner.advance(t)` 按构造只读 `rows[0...t]`，所以第 k 天处理完的快照对当前库成立，当且仅当当前的 `rows[0...k]`
/// 与算它时逐字段相同（档案、种子、锚点、校准预算、引擎版本在快照里，另外比）。编排器给的 `earliestChange` 决定**从哪份**
/// 检查点起跑；这个摘要决定**那份检查点还能不能用**——两者任何一个出错都退回更早的检查点或全量重放，而不是在变了的历史上续跑。
/// 它兜住的正是 `earliestChange` 算不准的边角：周期开始时刻被来源改动（旧的开始时刻 ingest 结果里没有）、recovery 按
/// sleepID 配到很远的睡眠、占位行因相邻周期挪动而换了日期、调用方漏报了变化。
///
/// 摘要 = SHA-256 over 逐行的规范字节：固定的域前缀，之后每行按 `FeatureRow` 的声明顺序写 v3 的 23 个字段（之后加的 ln SDNN、
/// 零步心率、步行心率、心率恢复只在有值时写标记字节 + 比特，见 `append`）——可选值先写一个有无字节，
/// `Double` / `Date` 写 IEEE 754 比特（小端，`Date` 取 `timeIntervalSinceReferenceDate`），`Bool` 一个字节，字符串写 UTF-8
/// 字节数（UInt32 小端）加字节；`labels` 按 `rawValue` 排序后写个数与各个串。前缀摘要是同一个哈希器在第 i 行之后的
/// `finalize()`，一次遍历取任意多个下标。
///
/// **为什么不直接哈希 JSON**：`FeatureRow.labels` 是 `Set`，合成的 Codable 按集合遍历顺序出数组，而 Swift 的哈希种子每个进程不同——
/// 同一行在两次启动里编出不同字节，检查点就永远对不上（或更糟：偶尔对上）。
/// **覆盖面**：`FeatureRowDigestTests` 用 `Mirror` 钉住 `FeatureRow` 的全部存储属性名与这里写的字段一一对应——引擎给行加了字段
/// 而这里没跟上，那条测试先红；漏掉一个字段 = 这个字段的变化不再让检查点失效。
enum FeatureRowDigest {

    /// 域前缀：字节布局改了就换版本号（旧检查点随之全部对不上、退回全量一次）。
    /// v2（阶段 4 Task 3）：行末加 `isWorkday`（可选 Bool：有无字节 + 值字节）。
    /// v3（阶段 4 Task 4）：行末再加 `hardwareChanged`（Bool 一个字节）。换设备日期变了 → 标记挪了行 → 覆盖到那一行的检查点全部对不上。
    /// 改名 Longroad（裁定 R-P6-33，上架前）：前缀里的产品名随之换，字节布局不变、版本号不变。改名前写下的检查点因此全部对不上、
    /// 退回全量一次——新 bundle id 下旧行只可能经备份导入进来，而导入本来就整段重放（`ImportReplay`）。
    static let domain = Data("Longroad.FeatureRowDigest.v3".utf8)

    /// `rows[0...i]` 的摘要（小写十六进制），对 `indices` 里每个 `0 ≤ i < rows.count` 的下标各一个；越界的下标不在结果里。
    static func prefixDigests(of rows: [FeatureRow], at indices: Set<Int>) -> [Int: String] {
        let wanted = indices.filter { $0 >= 0 && $0 < rows.count }
        guard let last = wanted.max() else { return [:] }
        var hasher = SHA256()
        hasher.update(data: domain)
        var buffer = Data()
        buffer.reserveCapacity(256)
        var digests: [Int: String] = [:]
        for index in 0...last {
            buffer.removeAll(keepingCapacity: true)
            append(rows[index], to: &buffer)
            hasher.update(data: buffer)
            if wanted.contains(index) {
                digests[index] = hasher.finalize().map { byte in
                    let hex = String(byte, radix: 16)
                    return byte < 16 ? "0" + hex : hex
                }.joined()
            }
        }
        return digests
    }

    /// 与 `FeatureRow` 的存储属性一一对应、按声明顺序（`FeatureRowDigestTests.coversEveryStoredProperty` 钉住名单）。
    static let coveredFields: [String] = [
        "cycleID", "cycleStart", "timezoneOffset", "labels",
        "lnRMSSD", "sleepRHR", "spo2", "skinTemp", "isCalibrating", "isScored",
        "totalSleepTime", "remTime", "slowWaveTime", "respiratoryRate", "sleepOnset", "sleepEnd",
        "strain", "steps", "walkingSpeed", "vo2Max", "standHours",
        "isWorkday", "hardwareChanged", "lnSDNN", "precedingDaytimeZeroStepHR",
        "walkingHeartRate", "heartRateRecovery",
    ]

    private static func append(_ row: FeatureRow, to buffer: inout Data) {
        append(row.cycleID.rawValue, to: &buffer)
        append(row.cycleStart, to: &buffer)
        append(row.timezoneOffset, to: &buffer)
        let labels = row.labels.map(\.rawValue).sorted()
        append(UInt32(labels.count), to: &buffer)
        for label in labels { append(label, to: &buffer) }
        append(optional: row.lnRMSSD, to: &buffer)
        append(optional: row.sleepRHR, to: &buffer)
        append(optional: row.spo2, to: &buffer)
        append(optional: row.skinTemp, to: &buffer)
        buffer.append(row.isCalibrating ? 1 : 0)
        buffer.append(row.isScored ? 1 : 0)
        append(optional: row.totalSleepTime, to: &buffer)
        append(optional: row.remTime, to: &buffer)
        append(optional: row.slowWaveTime, to: &buffer)
        append(optional: row.respiratoryRate, to: &buffer)
        append(optional: row.sleepOnset, to: &buffer)
        append(optional: row.sleepEnd, to: &buffer)
        append(optional: row.strain, to: &buffer)
        append(optional: row.steps, to: &buffer)
        append(optional: row.walkingSpeed, to: &buffer)
        append(optional: row.vo2Max, to: &buffer)
        append(optional: row.standHours, to: &buffer)
        append(optional: row.isWorkday, to: &buffer)
        buffer.append(row.hardwareChanged ? 1 : 0)
        // 车道 I T38 第二部分：只有 SDNN 的表的 ln SDNN 只在有值时写（标记字节 2 + 比特）——没有它的行（WHOOP 与写 RMSSD 的表）
        // 字节与 v3 逐字节相同，旧检查点照用；有它的行按内容区分。
        if let lnSDNN = row.lnSDNN {
            buffer.append(2)
            append(lnSDNN, to: &buffer)
        }
        // 阶段 7 Task 13：夜前白天零步心率同样只在有值时写（标记字节 3）；没有它的行与 v3 逐字节相同。
        if let zeroStep = row.precedingDaytimeZeroStepHR {
            buffer.append(3)
            append(zeroStep, to: &buffer)
        }
        // 阶段 7 Task 18：两个心肺字段同样只在有值时写（标记字节 4、5）；没有它们的行与 v3 逐字节相同（计划写「域升一版」，
        // 照 T38 / T13 的做法改成标记字节，不升域：WHOOP 单持与不记这两项的手表的检查点照用）。
        if let walking = row.walkingHeartRate {
            buffer.append(4)
            append(walking, to: &buffer)
        }
        if let recovery = row.heartRateRecovery {
            buffer.append(5)
            append(recovery, to: &buffer)
        }
    }

    private static func append(_ value: Double, to buffer: inout Data) {
        withUnsafeBytes(of: value.bitPattern.littleEndian) { buffer.append(contentsOf: $0) }
    }

    private static func append(_ value: Date, to buffer: inout Data) {
        append(value.timeIntervalSinceReferenceDate, to: &buffer)
    }

    private static func append(_ value: UInt32, to buffer: inout Data) {
        withUnsafeBytes(of: value.littleEndian) { buffer.append(contentsOf: $0) }
    }

    private static func append(_ value: String, to buffer: inout Data) {
        let bytes = Array(value.utf8)
        append(UInt32(bytes.count), to: &buffer)
        buffer.append(contentsOf: bytes)
    }

    private static func append(optional value: Double?, to buffer: inout Data) {
        guard let value else {
            buffer.append(0)
            return
        }
        buffer.append(1)
        append(value, to: &buffer)
    }

    private static func append(optional value: Bool?, to buffer: inout Data) {
        guard let value else {
            buffer.append(0)
            return
        }
        buffer.append(1)
        buffer.append(value ? 1 : 0)
    }

    private static func append(optional value: Date?, to buffer: inout Data) {
        guard let value else {
            buffer.append(0)
            return
        }
        buffer.append(1)
        append(value, to: &buffer)
    }
}
